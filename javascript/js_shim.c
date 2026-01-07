/*
 * js_shim.c - Token shim for JavaScript ES5.1 parser
 *
 * This layer sits between yylex_raw() and yyparse() to:
 *   1. Implement Automatic Semicolon Insertion (ASI)
 *   2. Update the lexer goal state (GOAL_DIV vs GOAL_REGEXP)
 *   3. Provide lookahead caching for ASI decisions
 */

#include <stdio.h>
#include <stdlib.h>
#include "y.tab.h"
#include "ast.h"

/* Goal state for regex vs division - shared with lexer */
typedef enum { GOAL_DIV, GOAL_REGEXP } LexGoal;
LexGoal g_goal = GOAL_REGEXP;  /* Start in REGEXP mode for program start */

/* Line terminator flag - set by lexer */
int g_saw_line_terminator = 0;

/* Raw lexer function */
extern int yylex_raw(void);

/* Semantic value from lexer */
extern YYSTYPE yylval;

/* Last significant token returned */
static int last_sig_tok = 0;

/* Lookahead cache */
static int has_cached_token = 0;
static int cached_token = 0;
static YYSTYPE cached_yylval;
static int cached_saw_line_term = 0;

/* Pending semicolon injection */
static int pending_semi = 0;

/* Error reporting */
extern int yylineno;
void yyerror(const char *msg);

/*
 * can_end_stmt - Returns true if token can end a statement
 *
 * These are tokens that, if followed by a newline or certain other tokens,
 * may trigger ASI.
 */
static int can_end_stmt(int tok)
{
    switch (tok) {
    /* Identifiers and literals */
    case TOK_IDENT:
    case TOK_NUM:
    case TOK_STR:
    case TOK_REGEXP:
    case TOK_TRUE:
    case TOK_FALSE:
    case TOK_NULL:
    case TOK_THIS:
    /* Closing delimiters */
    case ')':
    case ']':
    case '}':
    /* Postfix operators */
    case TOK_INC:
    case TOK_DEC:
    /* Keywords that can end statements */
    case TOK_BREAK:
    case TOK_CONTINUE:
    case TOK_RETURN:
    case TOK_DEBUGGER:
        return 1;
    default:
        return 0;
    }
}

/*
 * is_restricted_token - Returns true if token is a restricted production keyword
 *
 * These keywords cannot have a line terminator before their operand:
 *   throw [no LineTerminator here] Expression
 *   return [no LineTerminator here] Expression (optional)
 *   break [no LineTerminator here] Identifier (optional)
 *   continue [no LineTerminator here] Identifier (optional)
 *   ++ / -- in postfix (handled separately)
 */
static int is_restricted_token(int tok)
{
    return tok == TOK_THROW;
}

/*
 * update_goal - Update the lexer goal based on returned token
 *
 * After returning certain tokens, we know whether the next / should be
 * interpreted as division or the start of a regex literal.
 */
static void update_goal(int tok)
{
    switch (tok) {
    /*
     * GOAL_DIV: After these tokens, / is division
     * (tokens that end an expression)
     */
    case TOK_IDENT:
    case TOK_NUM:
    case TOK_STR:
    case TOK_REGEXP:
    case TOK_TRUE:
    case TOK_FALSE:
    case TOK_NULL:
    case TOK_THIS:
    case ')':
    case ']':
    case '}':
    case TOK_INC:
    case TOK_DEC:
        g_goal = GOAL_DIV;
        break;

    /*
     * GOAL_REGEXP: After these tokens, / starts a regex
     * (tokens that open an expression position)
     */
    case ';':
    case ',':
    case '(':
    case '[':
    case '{':
    case ':':
    case '?':
    case '!':
    case '~':
    case '+':
    case '-':
    case '*':
    case '/':
    case '%':
    case '<':
    case '>':
    case '=':
    case '&':
    case '|':
    case '^':
    case TOK_RETURN:
    case TOK_THROW:
    case TOK_CASE:
    case TOK_DELETE:
    case TOK_VOID:
    case TOK_TYPEOF:
    case TOK_NEW:
    case TOK_IN:
    case TOK_INSTANCEOF:
    case TOK_EQEQ:
    case TOK_NEQ:
    case TOK_EQEQEQ:
    case TOK_NEQEQ:
    case TOK_LE:
    case TOK_GE:
    case TOK_ANDAND:
    case TOK_OROR:
    case TOK_SHL:
    case TOK_SHR:
    case TOK_USHR:
    case TOK_ADD_ASSIGN:
    case TOK_SUB_ASSIGN:
    case TOK_MUL_ASSIGN:
    case TOK_DIV_ASSIGN:
    case TOK_MOD_ASSIGN:
    case TOK_SHL_ASSIGN:
    case TOK_SHR_ASSIGN:
    case TOK_USHR_ASSIGN:
    case TOK_AND_ASSIGN:
    case TOK_OR_ASSIGN:
    case TOK_XOR_ASSIGN:
    /* Control flow keywords that are followed by statements */
    case TOK_IF:
    case TOK_ELSE:
    case TOK_WHILE:
    case TOK_DO:
    case TOK_FOR:
    case TOK_WITH:
    case TOK_SWITCH:
    case TOK_TRY:
    case TOK_CATCH:
    case TOK_FINALLY:
        g_goal = GOAL_REGEXP;
        break;

    default:
        /* Keep current goal for other tokens */
        break;
    }
}

/*
 * get_next_raw_token - Get next token from cache or raw lexer
 */
static int get_next_raw_token(void)
{
    if (has_cached_token) {
        has_cached_token = 0;
        yylval = cached_yylval;
        g_saw_line_terminator = cached_saw_line_term;
        return cached_token;
    }
    return yylex_raw();
}

/*
 * cache_token - Push a token back into the cache
 */
static void cache_token(int tok)
{
    has_cached_token = 1;
    cached_token = tok;
    cached_yylval = yylval;
    cached_saw_line_term = g_saw_line_terminator;
}

/*
 * yylex - Main lexer function called by parser
 *
 * Implements ASI by potentially injecting semicolons and manages
 * the lexer goal state.
 */
int yylex(void)
{
    int tok;

    /* Return pending injected semicolon */
    if (pending_semi) {
        pending_semi = 0;
        g_goal = GOAL_REGEXP;  /* After ; we can start a new expression */
        last_sig_tok = ';';
        return ';';
    }

    /* Get next token */
    tok = get_next_raw_token();

    /*
     * ASI Rule 1: Insert semicolon before } if previous token can end statement
     */
    if (tok == '}' && can_end_stmt(last_sig_tok)) {
        cache_token(tok);
        g_goal = GOAL_REGEXP;
        last_sig_tok = ';';
        return ';';
    }

    /*
     * ASI Rule 2: Insert semicolon at EOF if previous token can end statement
     */
    if (tok == 0 && can_end_stmt(last_sig_tok)) {
        pending_semi = 0;  /* Don't inject another after this */
        last_sig_tok = ';';
        return ';';
    }

    /*
     * ASI Rule 3: Insert semicolon when there's a line terminator and
     * the previous token can end a statement
     */
    if (g_saw_line_terminator && can_end_stmt(last_sig_tok)) {
        /*
         * Restricted production check:
         * throw [no LineTerminator here] Expression
         * If throw is followed by newline, it's an error
         */
        if (is_restricted_token(last_sig_tok)) {
            yyerror("illegal newline after throw");
            /* Continue anyway to see more errors */
        }

        /*
         * Handle postfix ++/-- restricted production:
         * If we see ++ or -- after a newline following an expression,
         * they become prefix operators of the next statement, so insert ;
         */
        if (tok == TOK_INC || tok == TOK_DEC) {
            cache_token(tok);
            g_goal = GOAL_REGEXP;
            last_sig_tok = ';';
            return ';';
        }

        /*
         * Check if the next token could continue the current statement.
         * If not, insert a semicolon.
         */
        switch (tok) {
        /* Tokens that could continue an expression */
        case '.':
        case '(':
        case '[':
        case TOK_EQEQ:
        case TOK_NEQ:
        case TOK_EQEQEQ:
        case TOK_NEQEQ:
        case TOK_LE:
        case TOK_GE:
        case '<':
        case '>':
        case TOK_ANDAND:
        case TOK_OROR:
        case TOK_SHL:
        case TOK_SHR:
        case TOK_USHR:
        case '+':
        case '-':
        case '*':
        case '/':
        case '%':
        case '&':
        case '|':
        case '^':
        case '=':
        case TOK_ADD_ASSIGN:
        case TOK_SUB_ASSIGN:
        case TOK_MUL_ASSIGN:
        case TOK_DIV_ASSIGN:
        case TOK_MOD_ASSIGN:
        case TOK_SHL_ASSIGN:
        case TOK_SHR_ASSIGN:
        case TOK_USHR_ASSIGN:
        case TOK_AND_ASSIGN:
        case TOK_OR_ASSIGN:
        case TOK_XOR_ASSIGN:
        case TOK_IN:
        case TOK_INSTANCEOF:
        case '?':
        case ':':
        case ',':
            /* Don't insert semicolon - token continues expression */
            break;

        default:
            /* Insert semicolon - token likely starts new statement */
            cache_token(tok);
            g_goal = GOAL_REGEXP;
            last_sig_tok = ';';
            return ';';
        }
    }

    /* Update goal for next token and record this token */
    update_goal(tok);
    last_sig_tok = tok;

    return tok;
}

/*
 * set_goal_regexp - Called from parser via SetRegExp nonterminal
 */
void set_goal_regexp(void)
{
    g_goal = GOAL_REGEXP;
}

/*
 * set_goal_div - Called from parser via SetDiv nonterminal
 */
void set_goal_div(void)
{
    g_goal = GOAL_DIV;
}
