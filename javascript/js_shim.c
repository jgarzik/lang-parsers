/*
 * js_shim.c - ECMA-262 5.1 ASI and lexical goal shim
 *
 * Sits between yylex_raw() (js.l) and yyparse() (es51.y) to implement:
 *   1. Automatic Semicolon Insertion (ECMA-262 5.1 section 7.9)
 *   2. Restricted productions ([no LineTerminator here]: return, break,
 *      continue, throw, postfix ++/--)
 *   3. Lexical goal switching (InputElementDiv vs. InputElementRegExp,
 *      ECMA-262 5.1 section 7)
 *
 * A unified delimiter stack distinguishes statement headers (`if (...)`,
 * `while (...)`, `for (...)`, `with (...)`), expression parentheses,
 * array brackets, statement blocks, function bodies, and object literals.
 */

#include <stdbool.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include "ast.h"
#include "y.tab.h"

typedef enum { GOAL_DIV, GOAL_REGEXP } LexGoal;
LexGoal g_goal = GOAL_REGEXP;

int g_saw_line_terminator = 0;

extern int yylex_raw(void);
extern YYSTYPE yylval;
extern int lex_lineno;
extern int lex_col;
extern const char *lex_filename;
extern int lex_errors;

void yyerror(const char *msg);

/* ========== Delimiter Context Stack ========== */

typedef enum {
    DELIM_PAREN_EXPR,       /* (expr) or call(args) */
    DELIM_PAREN_STMT_HEAD,  /* if(...), while(...), for(...), with(...), switch(...), catch(...) */
    DELIM_PAREN_FUNC,       /* function f(...) */
    DELIM_BRACKET,          /* [...] */
    DELIM_BRACE_BLOCK,      /* { stmts } */
    DELIM_BRACE_OBJECT,     /* { key: val } */
    DELIM_BRACE_FUNC_DECL,  /* function f() { ... } (declaration) */
    DELIM_BRACE_FUNC_EXPR   /* function() { ... } (expression) */
} DelimKind;

#define MAX_DELIM_DEPTH 512
static DelimKind delim_stack[MAX_DELIM_DEPTH];
static int delim_top = 0;

/* Track whether a pending `function` keyword is an expression vs decl. */
static bool pending_func_is_expr = false;
static bool in_func_header = false;
static bool pending_do_while_cond = false;
static int do_depth = 0;
static int ternary_depth = 0;

/* Last significant token returned to yyparse() */
static int last_tok = 0;
static DelimKind last_closed_delim = DELIM_BRACE_BLOCK;

/* Single-token lookahead cache */
static bool has_cached = false;
static int cached_tok = 0;
static YYSTYPE cached_lval;
static int cached_nl = 0;

static DelimKind current_delim(void) {
    if (delim_top == 0)
        return DELIM_BRACE_BLOCK;
    return delim_stack[delim_top - 1];
}

static bool in_stmt_context(void) {
    DelimKind d = current_delim();
    return d == DELIM_BRACE_BLOCK ||
           d == DELIM_BRACE_FUNC_DECL ||
           d == DELIM_BRACE_FUNC_EXPR;
}

static bool is_expr_prefix_tok(int tok) {
    switch (tok) {
    case '(': case '[': case ',': case '=': case '?':
    case '!': case '~': case '+': case '-': case '*': case '/': case '%':
    case '<': case '>': case '&': case '|': case '^':
    case TOK_RETURN: case TOK_THROW: case TOK_CASE: case TOK_NEW:
    case TOK_DELETE: case TOK_VOID: case TOK_TYPEOF:
    case TOK_IN: case TOK_INSTANCEOF:
    case TOK_EQEQ: case TOK_NEQ: case TOK_EQEQEQ: case TOK_NEQEQ:
    case TOK_LE: case TOK_GE: case TOK_ANDAND: case TOK_OROR:
    case TOK_SHL: case TOK_SHR: case TOK_USHR:
    case TOK_ADD_ASSIGN: case TOK_SUB_ASSIGN: case TOK_MUL_ASSIGN:
    case TOK_DIV_ASSIGN: case TOK_MOD_ASSIGN: case TOK_SHL_ASSIGN:
    case TOK_SHR_ASSIGN: case TOK_USHR_ASSIGN: case TOK_AND_ASSIGN:
    case TOK_OR_ASSIGN: case TOK_XOR_ASSIGN:
        return true;
    case ':':
        /* ':' starts an expression only inside an object literal or ternary */
        return current_delim() == DELIM_BRACE_OBJECT || ternary_depth > 0;
    default:
        return false;
    }
}

static bool is_stmt_head_kw(int tok) {
    return tok == TOK_IF || tok == TOK_WHILE || tok == TOK_FOR ||
           tok == TOK_WITH || tok == TOK_SWITCH || tok == TOK_CATCH;
}

static bool can_end_stmt(int tok) {
    switch (tok) {
    case TOK_IDENT:
    case TOK_NUM:
    case TOK_STR:
    case TOK_REGEXP:
    case TOK_TRUE:
    case TOK_FALSE:
    case TOK_NULL:
    case TOK_THIS:
    case ']':
    case TOK_INC:
    case TOK_DEC:
    case TOK_BREAK:
    case TOK_CONTINUE:
    case TOK_RETURN:
    case TOK_DEBUGGER:
        return true;
    case ')':
        /* Only expression/call parens (and do-while cond) can end a stmt */
        return last_closed_delim == DELIM_PAREN_EXPR || pending_do_while_cond;
    case '}':
        /* Only object literals and function expressions can end a stmt */
        return last_closed_delim == DELIM_BRACE_OBJECT ||
               last_closed_delim == DELIM_BRACE_FUNC_EXPR;
    default:
        return false;
    }
}

static bool can_continue_expr(int tok) {
    switch (tok) {
    case '.': case '(': case '[': case '?': case ':': case ',':
    case '=': case '+': case '-': case '*': case '/': case '%':
    case '<': case '>': case '&': case '|': case '^':
    case TOK_EQEQ: case TOK_NEQ: case TOK_EQEQEQ: case TOK_NEQEQ:
    case TOK_LE: case TOK_GE: case TOK_ANDAND: case TOK_OROR:
    case TOK_SHL: case TOK_SHR: case TOK_USHR:
    case TOK_ADD_ASSIGN: case TOK_SUB_ASSIGN: case TOK_MUL_ASSIGN:
    case TOK_DIV_ASSIGN: case TOK_MOD_ASSIGN: case TOK_SHL_ASSIGN:
    case TOK_SHR_ASSIGN: case TOK_USHR_ASSIGN: case TOK_AND_ASSIGN:
    case TOK_OR_ASSIGN: case TOK_XOR_ASSIGN:
    case TOK_IN: case TOK_INSTANCEOF:
        return true;
    default:
        return false;
    }
}

static void update_goal(int tok) {
    switch (tok) {
    case TOK_IDENT:
    case TOK_NUM:
    case TOK_STR:
    case TOK_REGEXP:
    case TOK_TRUE:
    case TOK_FALSE:
    case TOK_NULL:
    case TOK_THIS:
    case ']':
    case TOK_INC:
    case TOK_DEC:
        g_goal = GOAL_DIV;
        break;
    case ')':
        /* After `if (x)` / `while (x)` / `for (;;)`, `/` starts a regex! */
        g_goal = (last_closed_delim == DELIM_PAREN_STMT_HEAD) ?
                 GOAL_REGEXP : GOAL_DIV;
        break;
    case '}':
        /* After a block or function declaration, `/` starts a regex! */
        g_goal = (last_closed_delim == DELIM_BRACE_OBJECT ||
                  last_closed_delim == DELIM_BRACE_FUNC_EXPR) ?
                 GOAL_DIV : GOAL_REGEXP;
        break;
    default:
        g_goal = GOAL_REGEXP;
        break;
    }
}

static int fetch_raw(void) {
    if (has_cached) {
        has_cached = false;
        yylval = cached_lval;
        g_saw_line_terminator = cached_nl;
        return cached_tok;
    }
    return yylex_raw();
}

static void push_cache(int tok, int saw_nl) {
    has_cached = true;
    cached_tok = tok;
    cached_lval = yylval;
    cached_nl = saw_nl;
}

/* Commit delimiter stack state when returning an actual token to yyparse(). */
static void commit_token(int tok) {
    if (tok == TOK_DO) {
        do_depth++;
    } else if (tok == TOK_FUNCTION) {
        pending_func_is_expr = is_expr_prefix_tok(last_tok);
        in_func_header = true;
    } else if (tok == '?') {
        ternary_depth++;
    } else if (tok == ':' && ternary_depth > 0 &&
               current_delim() != DELIM_BRACE_OBJECT) {
        ternary_depth--;
    }

    if (tok == '(') {
        DelimKind kind = DELIM_PAREN_EXPR;
        if (in_func_header) {
            kind = DELIM_PAREN_FUNC;
        } else if (is_stmt_head_kw(last_tok)) {
            if (last_tok == TOK_WHILE && do_depth > 0) {
                /* Wait: only a `while` immediately after `do stmt` is do-while */
                kind = pending_do_while_cond ?
                       DELIM_PAREN_EXPR : DELIM_PAREN_STMT_HEAD;
            } else {
                kind = DELIM_PAREN_STMT_HEAD;
            }
        }
        if (delim_top < MAX_DELIM_DEPTH)
            delim_stack[delim_top++] = kind;
    } else if (tok == '[') {
        if (delim_top < MAX_DELIM_DEPTH)
            delim_stack[delim_top++] = DELIM_BRACKET;
    } else if (tok == '{') {
        DelimKind kind;
        if (in_func_header) {
            kind = pending_func_is_expr ?
                   DELIM_BRACE_FUNC_EXPR : DELIM_BRACE_FUNC_DECL;
            in_func_header = false;
        } else if (is_expr_prefix_tok(last_tok)) {
            kind = DELIM_BRACE_OBJECT;
        } else {
            kind = DELIM_BRACE_BLOCK;
        }
        if (delim_top < MAX_DELIM_DEPTH)
            delim_stack[delim_top++] = kind;
    } else if (tok == ')' || tok == ']' || tok == '}') {
        if (delim_top > 0)
            last_closed_delim = delim_stack[--delim_top];
        else
            last_closed_delim = DELIM_BRACE_BLOCK;
        if (tok == ')' && pending_do_while_cond) {
            /* Match `do stmt while (expr)` closing paren */
            if (do_depth > 0)
                do_depth--;
        }
    }

    /* Detect `while` right after a `do` body (e.g. `do { } while (x)`). */
    if (tok == TOK_WHILE && do_depth > 0 &&
        (last_tok == '}' || last_tok == ';')) {
        pending_do_while_cond = true;
    } else if (tok != '(' && last_tok == ')' && pending_do_while_cond) {
        pending_do_while_cond = false;
    }

    update_goal(tok);
    last_tok = tok;
}

int yylex(void) {
    int tok = fetch_raw();
    int saw_nl = g_saw_line_terminator;
    g_saw_line_terminator = 0;

    if (tok == TOK_LEX_ERROR)
        return tok;

    /*
     * Restricted production: `throw [no LineTerminator here] Expression`
     * (ECMA-262 5.1 section 12.13)
     */
    if (saw_nl && last_tok == TOK_THROW) {
        lex_errors++;
        fprintf(stderr, "%s:%d:%d: error: illegal newline after throw\n",
                lex_filename ? lex_filename : "<stdin>", lex_lineno, lex_col);
        return TOK_LEX_ERROR;
    }

    /*
     * Restricted productions: `return`, `break`, `continue` followed by a
     * LineTerminator ALWAYS trigger ASI (even before `(`, `[`, `+`, `/`, etc.).
     * (ECMA-262 5.1 section 7.9.1 / 12.7-12.9)
     */
    if (saw_nl &&
        (last_tok == TOK_RETURN || last_tok == TOK_BREAK ||
         last_tok == TOK_CONTINUE) &&
        tok != ';') {
        push_cache(tok, 0);
        g_goal = GOAL_REGEXP;
        last_tok = ';';
        return ';';
    }

    /*
     * ASI Rule 1 (before '}'): insert ';' before closing a statement block
     * (never inside an object literal), WITHOUT popping delim_stack yet.
     */
    if (tok == '}' && in_stmt_context() && can_end_stmt(last_tok)) {
        push_cache(tok, 0);
        g_goal = GOAL_REGEXP;
        last_tok = ';';
        return ';';
    }

    /*
     * ASI Rule 2 (at EOF): insert ';' if previous token can end a statement.
     */
    if (tok == 0 && in_stmt_context() && can_end_stmt(last_tok)) {
        push_cache(0, 0);
        g_goal = GOAL_REGEXP;
        last_tok = ';';
        return ';';
    }

    /*
     * ASI after `do { ... } while (cond)` even on the same line (ES5.1/ES6).
     */
    if (pending_do_while_cond && last_tok == ')' && tok != ';') {
        pending_do_while_cond = false;
        push_cache(tok, saw_nl);
        g_goal = GOAL_REGEXP;
        last_tok = ';';
        return ';';
    }

    /*
     * ASI Rule 3 (LineTerminator in statement context):
     *   - Restricted production: `expr \n ++x` / `expr \n --x` -> insert ';'
     *   - General case: insert ';' when the next token cannot continue the
     *     current expression (never inside `(...)`, `[...]`, or `{obj}`).
     */
    if (saw_nl && in_stmt_context() && can_end_stmt(last_tok)) {
        if (tok == TOK_INC || tok == TOK_DEC) {
            push_cache(tok, 0);
            g_goal = GOAL_REGEXP;
            last_tok = ';';
            return ';';
        }
        if (tok != ';' && !can_continue_expr(tok)) {
            push_cache(tok, 0);
            g_goal = GOAL_REGEXP;
            last_tok = ';';
            return ';';
        }
    }

    commit_token(tok);
    return tok;
}

void set_goal_regexp(void) {
    g_goal = GOAL_REGEXP;
}

void set_goal_div(void) {
    g_goal = GOAL_DIV;
}
