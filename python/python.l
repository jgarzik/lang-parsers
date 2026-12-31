/*
 * python.l - Portable POSIX lex lexer for Python 3.9
 *
 * Uses a <BOL> (beginning-of-line) start condition and a thin yylex()
 * token-queue wrapper around yylex_raw() to emit Python INDENT, DEDENT,
 * NEWLINE, and ENDMARKER tokens in 100% portable POSIX lex — with no
 * flex-only <<EOF>>, input(), or unput() calls.
 *
 * Uniform CLI: [--ast | --dot | --tokens | --help] [file]
 */

%{
#include <ctype.h>
#include <stdbool.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include "ast.h"
#include "y.tab.h"

/* Expose raw scanner as yylex_raw(); our wrapper provides yylex(). */
#define yylex yylex_raw
static int yylex_raw(void);

extern int yyparse(void);
extern AstNode *parsed_ast;
extern int parse_errors;

/* ========== Location & Error Tracking ========== */

int lex_lineno = 1;
int lex_col = 1;
const char *lex_filename = "<stdin>";
int lex_errors = 0;

static void lex_error(const char *msg) {
    lex_errors++;
    fprintf(stderr, "%s:%d:%d: error: %s\n",
            lex_filename, lex_lineno, lex_col, msg);
}

/* ========== Indentation & Bracket State ========== */

#define MAX_INDENT 256
static int indent_stack[MAX_INDENT] = {0};
static int indent_top = 0;
static int paren_depth = 0;
static bool have_pending_indent = false;
static int pending_indent = 0;
static bool line_has_tokens = false;
static bool eof_flushed = false;
static bool started_bol = false;

/* Track mixed tabs and spaces (Python 3 TabError). */
static bool line_used_tab = false;
static bool line_used_space = false;

/* Track active string start condition for EOF error reporting. */
static int string_state = 0;
static int string_start_line = 1;
static bool string_is_raw = false;

/* Token queue for emitting INDENT / multiple DEDENTs / EOF tokens. */
typedef struct {
    int tok;
    YYSTYPE lval;
    int lineno;
    int col;
} QueuedTok;

#define MAX_QUEUE 512
static QueuedTok tok_queue[MAX_QUEUE];
static int queue_head = 0;
static int queue_tail = 0;

static void queue_push(int tok, YYSTYPE lval, int lineno, int col) {
    int next = (queue_tail + 1) % MAX_QUEUE;
    if (next == queue_head) {
        fprintf(stderr, "Token queue overflow\n");
        exit(1);
    }
    tok_queue[queue_tail].tok = tok;
    tok_queue[queue_tail].lval = lval;
    tok_queue[queue_tail].lineno = lineno;
    tok_queue[queue_tail].col = col;
    queue_tail = next;
}

static bool queue_empty(void) {
    return queue_head == queue_tail;
}

static QueuedTok queue_pop(void) {
    QueuedTok q = tok_queue[queue_head];
    queue_head = (queue_head + 1) % MAX_QUEUE;
    return q;
}

/* ========== Numeric Literal Helpers (PEP 515 underscores, 0o/0b/0x) ========== */

static void strip_underscores(const char *src, char *dst, size_t cap) {
    size_t j = 0;
    for (size_t i = 0; src[i] && j + 1 < cap; i++) {
        if (src[i] != '_')
            dst[j++] = src[i];
    }
    dst[j] = '\0';
}

static unsigned long long parse_py_int(const char *text) {
    char buf[256];
    strip_underscores(text, buf, sizeof(buf));
    if (buf[0] == '0' && (buf[1] == 'b' || buf[1] == 'B'))
        return strtoull(buf + 2, NULL, 2);
    if (buf[0] == '0' && (buf[1] == 'o' || buf[1] == 'O'))
        return strtoull(buf + 2, NULL, 8);
    if (buf[0] == '0' && (buf[1] == 'x' || buf[1] == 'X'))
        return strtoull(buf + 2, NULL, 16);
    return strtoull(buf, NULL, 10);
}

static double parse_py_float(const char *text) {
    char buf[256];
    strip_underscores(text, buf, sizeof(buf));
    size_t len = strlen(buf);
    if (len > 0 && (buf[len - 1] == 'j' || buf[len - 1] == 'J'))
        buf[len - 1] = '\0';
    return strtod(buf, NULL);
}

/* ========== Indentation Calculation ========== */

static int measure_indent(const char *ws) {
    int col = 0;
    bool has_space = false;
    bool has_tab = false;
    for (const char *p = ws; *p; p++) {
        if (*p == ' ') {
            col++;
            has_space = true;
        } else if (*p == '\t') {
            col = (col + 8) & ~7;
            has_tab = true;
        } else if (*p == '\f') {
            col = 0;
        }
    }
    if (has_space && has_tab) {
        lex_error("inconsistent use of tabs and spaces in indentation");
    } else if ((has_tab && line_used_space) || (has_space && line_used_tab)) {
        lex_error("inconsistent use of tabs and spaces in indentation");
    }
    if (has_tab)
        line_used_tab = true;
    if (has_space)
        line_used_space = true;
    return col;
}

static bool prefix_is_raw(const char *s) {
    for (const char *p = s; *p && *p != '\'' && *p != '"'; p++) {
        if (*p == 'r' || *p == 'R')
            return true;
    }
    return false;
}
%}

/* ========== Substitution Definitions (Python 3.9 Reference 2) ========== */

DIGIT           [0-9]
NONZERODIGIT    [1-9]
HEXDIGIT        [0-9a-fA-F]
OCTDIGIT        [0-7]
BINDIGIT        [01]
ID_START        [a-zA-Z_\x80-\xFF]
ID_CONT         [a-zA-Z0-9_\x80-\xFF]
ID              {ID_START}{ID_CONT}*

DECINTEGER      {NONZERODIGIT}("_"?{DIGIT})*|"0"+("_"?"0")*
HEXINTEGER      "0"[xX]("_"?{HEXDIGIT})+
OCTINTEGER      "0"[oO]("_"?{OCTDIGIT})+
BININTEGER      "0"[bB]("_"?{BINDIGIT})+
INTEGER         {DECINTEGER}|{HEXINTEGER}|{OCTINTEGER}|{BININTEGER}

EXPONENT        [eE][+-]?{DIGIT}("_"?{DIGIT})*
POINTFLOAT      ({DIGIT}("_"?{DIGIT})*)?"."{DIGIT}("_"?{DIGIT})*|{DIGIT}("_"?{DIGIT})*"."
FLOATNUMBER     {POINTFLOAT}{EXPONENT}?|{DIGIT}("_"?{DIGIT})*{EXPONENT}
IMAGNUMBER      ({FLOATNUMBER}|{DIGIT}("_"?{DIGIT})*)[jJ]

STRPREFIX       ([fFrRbBuU]|[fF][rR]|[rR][fF]|[bB][rR]|[rR][bB])

%x BOL STRING_SQ STRING_DQ STRING_TSQ STRING_TDQ

%%
    if (!started_bol) {
        started_bol = true;
        BEGIN(BOL);
    }

 /* ========== Beginning-of-line Indentation State (<BOL>) ========== */
<BOL>[ \t\f]*#[^\r\n]*(\r\n|\r|\n) {
                    lex_lineno++;
                    lex_col = 1;
                }
<BOL>[ \t\f]*(\r\n|\r|\n) {
                    lex_lineno++;
                    lex_col = 1;
                }
<BOL>[ \t\f]*#[^\r\n]* {
                    lex_col += yyleng;
                }
<BOL>[ \t\f]+   {
                    pending_indent = measure_indent(yytext);
                    have_pending_indent = true;
                    lex_col += yyleng;
                    BEGIN(INITIAL);
                }
<BOL>.          {
                    yyless(0);
                    pending_indent = 0;
                    have_pending_indent = true;
                    BEGIN(INITIAL);
                }

 /* ========== Keywords (Python 3.9 Reference 2.3.1) ========== */
"False"         { lex_col += yyleng; return KW_FALSE; }
"None"          { lex_col += yyleng; return KW_NONE; }
"True"          { lex_col += yyleng; return KW_TRUE; }
"and"           { lex_col += yyleng; return KW_AND; }
"as"            { lex_col += yyleng; return KW_AS; }
"assert"        { lex_col += yyleng; return KW_ASSERT; }
"async"         { lex_col += yyleng; return KW_ASYNC; }
"await"         { lex_col += yyleng; return KW_AWAIT; }
"break"         { lex_col += yyleng; return KW_BREAK; }
"class"         { lex_col += yyleng; return KW_CLASS; }
"continue"      { lex_col += yyleng; return KW_CONTINUE; }
"def"           { lex_col += yyleng; return KW_DEF; }
"del"           { lex_col += yyleng; return KW_DEL; }
"elif"          { lex_col += yyleng; return KW_ELIF; }
"else"          { lex_col += yyleng; return KW_ELSE; }
"except"        { lex_col += yyleng; return KW_EXCEPT; }
"finally"       { lex_col += yyleng; return KW_FINALLY; }
"for"           { lex_col += yyleng; return KW_FOR; }
"from"          { lex_col += yyleng; return KW_FROM; }
"global"        { lex_col += yyleng; return KW_GLOBAL; }
"if"            { lex_col += yyleng; return KW_IF; }
"import"        { lex_col += yyleng; return KW_IMPORT; }
"in"            { lex_col += yyleng; return KW_IN; }
"is"            { lex_col += yyleng; return KW_IS; }
"lambda"        { lex_col += yyleng; return KW_LAMBDA; }
"nonlocal"      { lex_col += yyleng; return KW_NONLOCAL; }
"not"           { lex_col += yyleng; return KW_NOT; }
"or"            { lex_col += yyleng; return KW_OR; }
"pass"          { lex_col += yyleng; return KW_PASS; }
"raise"         { lex_col += yyleng; return KW_RAISE; }
"return"        { lex_col += yyleng; return KW_RETURN; }
"try"           { lex_col += yyleng; return KW_TRY; }
"while"         { lex_col += yyleng; return KW_WHILE; }
"with"          { lex_col += yyleng; return KW_WITH; }
"yield"         { lex_col += yyleng; return KW_YIELD; }

 /* ========== String Literals (must precede {ID} for prefixes) ========== */
{STRPREFIX}?\"\"\" {
                    lex_col += yyleng;
                    string_state = 3;
                    string_start_line = lex_lineno;
                    string_is_raw = prefix_is_raw(yytext);
                    BEGIN(STRING_TDQ);
                    yymore();
                }
{STRPREFIX}?"'''" {
                    lex_col += yyleng;
                    string_state = 4;
                    string_start_line = lex_lineno;
                    string_is_raw = prefix_is_raw(yytext);
                    BEGIN(STRING_TSQ);
                    yymore();
                }
{STRPREFIX}?\"  {
                    lex_col += yyleng;
                    string_state = 1;
                    string_start_line = lex_lineno;
                    string_is_raw = prefix_is_raw(yytext);
                    BEGIN(STRING_DQ);
                    yymore();
                }
{STRPREFIX}?\'  {
                    lex_col += yyleng;
                    string_state = 2;
                    string_start_line = lex_lineno;
                    string_is_raw = prefix_is_raw(yytext);
                    BEGIN(STRING_SQ);
                    yymore();
                }

<STRING_DQ>\"   {
                    lex_col += yyleng;
                    string_state = 0;
                    BEGIN(INITIAL);
                    yylval.sval = strdup(yytext);
                    return STRING;
                }
<STRING_DQ>\\(\r\n|\r|\n) {
                    lex_lineno++;
                    lex_col = 1;
                    yymore();
                }
<STRING_DQ>\\.  { lex_col += 2; yymore(); }
<STRING_DQ>\r\n|\r|\n {
                    lex_error("unterminated string literal");
                    lex_lineno++;
                    lex_col = 1;
                    string_state = 0;
                    BEGIN(INITIAL);
                    return LEX_ERROR;
                }
<STRING_DQ>.    { lex_col++; yymore(); }

<STRING_SQ>\'   {
                    lex_col += yyleng;
                    string_state = 0;
                    BEGIN(INITIAL);
                    yylval.sval = strdup(yytext);
                    return STRING;
                }
<STRING_SQ>\\(\r\n|\r|\n) {
                    lex_lineno++;
                    lex_col = 1;
                    yymore();
                }
<STRING_SQ>\\.  { lex_col += 2; yymore(); }
<STRING_SQ>\r\n|\r|\n {
                    lex_error("unterminated string literal");
                    lex_lineno++;
                    lex_col = 1;
                    string_state = 0;
                    BEGIN(INITIAL);
                    return LEX_ERROR;
                }
<STRING_SQ>.    { lex_col++; yymore(); }

<STRING_TDQ>\"\"\" {
                    lex_col += 3;
                    string_state = 0;
                    BEGIN(INITIAL);
                    yylval.sval = strdup(yytext);
                    return STRING;
                }
<STRING_TDQ>\\. { lex_col += 2; yymore(); }
<STRING_TDQ>\r\n|\r|\n { lex_lineno++; lex_col = 1; yymore(); }
<STRING_TDQ>.   { lex_col++; yymore(); }

<STRING_TSQ>"'''" {
                    lex_col += 3;
                    string_state = 0;
                    BEGIN(INITIAL);
                    yylval.sval = strdup(yytext);
                    return STRING;
                }
<STRING_TSQ>\\. { lex_col += 2; yymore(); }
<STRING_TSQ>\r\n|\r|\n { lex_lineno++; lex_col = 1; yymore(); }
<STRING_TSQ>.   { lex_col++; yymore(); }

 /* ========== Identifiers (PEP 3131 UTF-8) ========== */
{ID}            {
                    lex_col += yyleng;
                    yylval.sval = strdup(yytext);
                    return NAME;
                }

 /* ========== Numeric Literals ========== */
{IMAGNUMBER}    {
                    lex_col += yyleng;
                    yylval.dval = parse_py_float(yytext);
                    return IMAG_NUM;
                }
{FLOATNUMBER}   {
                    lex_col += yyleng;
                    yylval.dval = parse_py_float(yytext);
                    return FLOAT_NUM;
                }
{INTEGER}       {
                    lex_col += yyleng;
                    yylval.uval = parse_py_int(yytext);
                    return NUMBER;
                }

 /* ========== Operators & Delimiters ========== */
"**="           { lex_col += yyleng; return STARSTAREQ; }
"//="           { lex_col += yyleng; return SLASHSLASHEQ; }
"<<="           { lex_col += yyleng; return LSHIFTEQ; }
">>="           { lex_col += yyleng; return RSHIFTEQ; }
"**"            { lex_col += yyleng; return STARSTAR; }
"//"            { lex_col += yyleng; return SLASHSLASH; }
"<<"            { lex_col += yyleng; return LSHIFT; }
">>"            { lex_col += yyleng; return RSHIFT; }
"<="            { lex_col += yyleng; return LTEQ; }
">="            { lex_col += yyleng; return GTEQ; }
"=="            { lex_col += yyleng; return EQEQ; }
"!="            { lex_col += yyleng; return NOTEQ; }
":="            { lex_col += yyleng; return COLONEQUAL; }
"->"            { lex_col += yyleng; return ARROW; }
"..."           { lex_col += yyleng; return ELLIPSIS; }
"+="            { lex_col += yyleng; return PLUSEQ; }
"-="            { lex_col += yyleng; return MINUSEQ; }
"*="            { lex_col += yyleng; return STAREQ; }
"/="            { lex_col += yyleng; return SLASHEQ; }
"%="            { lex_col += yyleng; return PERCENTEQ; }
"@="            { lex_col += yyleng; return ATEQ; }
"&="            { lex_col += yyleng; return AMPEQ; }
"|="            { lex_col += yyleng; return BAREQ; }
"^="            { lex_col += yyleng; return CARETEQ; }

"("             { lex_col++; paren_depth++; return '('; }
"["             { lex_col++; paren_depth++; return '['; }
"{"             { lex_col++; paren_depth++; return '{'; }
")"             {
                    lex_col++;
                    if (paren_depth == 0) {
                        lex_error("unmatched ')'");
                        return LEX_ERROR;
                    }
                    paren_depth--;
                    return ')';
                }
"]"             {
                    lex_col++;
                    if (paren_depth == 0) {
                        lex_error("unmatched ']'");
                        return LEX_ERROR;
                    }
                    paren_depth--;
                    return ']';
                }
"}"             {
                    lex_col++;
                    if (paren_depth == 0) {
                        lex_error("unmatched '}'");
                        return LEX_ERROR;
                    }
                    paren_depth--;
                    return '}';
                }

[+\-*/%@&|^~<>=:,;.] {
                    lex_col++;
                    return (unsigned char)yytext[0];
                }

 /* ========== Comments, Line Continuations, Whitespace ========== */
#[^\r\n]*       { lex_col += yyleng; }

\\(\r\n|\r|\n)  { lex_lineno++; lex_col = 1; }

\r\n|\r|\n      {
                    lex_lineno++;
                    lex_col = 1;
                    if (paren_depth == 0) {
                        BEGIN(BOL);
                        return NEWLINE;
                    }
                }

[ \t\f]+        { lex_col += yyleng; }

 /* ========== Unrecognized Character ========== */
.               {
                    lex_error("unexpected character");
                    lex_col++;
                    return LEX_ERROR;
                }

%%

#undef yylex

int yywrap(void) {
    return 1;
}

/*
 * Token-queue wrapper implementing Python's logical-line INDENT/DEDENT
 * and EOF synthesis on top of pure POSIX yylex_raw().
 */
int yylex(void) {
    if (!queue_empty()) {
        QueuedTok q = queue_pop();
        yylval = q.lval;
        return q.tok;
    }

    int tok = yylex_raw();
    YYSTYPE saved_lval = yylval;
    int saved_line = lex_lineno;
    int saved_col = lex_col;
    YYSTYPE zero_lval;
    memset(&zero_lval, 0, sizeof(zero_lval));

    if (tok == 0) {
        if (eof_flushed)
            return 0;
        eof_flushed = true;

        if (string_state != 0) {
            lex_errors++;
            fprintf(stderr, "%s:%d:1: error: unterminated string at EOF\n",
                    lex_filename, string_start_line);
            return LEX_ERROR;
        }
        if (paren_depth > 0) {
            lex_error("unclosed bracket at EOF");
            return LEX_ERROR;
        }
        if (line_has_tokens) {
            queue_push(NEWLINE, zero_lval, saved_line, saved_col);
            line_has_tokens = false;
        }
        while (indent_top > 0) {
            indent_top--;
            queue_push(DEDENT, zero_lval, saved_line, saved_col);
        }
        queue_push(ENDMARKER, zero_lval, saved_line, saved_col);
        QueuedTok q = queue_pop();
        yylval = q.lval;
        return q.tok;
    }

    if (have_pending_indent) {
        have_pending_indent = false;
        if (pending_indent > indent_stack[indent_top]) {
            if (indent_top + 1 >= MAX_INDENT) {
                lex_error("indentation depth limit exceeded");
                return LEX_ERROR;
            }
            indent_stack[++indent_top] = pending_indent;
            queue_push(INDENT, zero_lval, saved_line, saved_col);
        } else if (pending_indent < indent_stack[indent_top]) {
            while (indent_top > 0 &&
                   pending_indent < indent_stack[indent_top]) {
                indent_top--;
                queue_push(DEDENT, zero_lval, saved_line, saved_col);
            }
            if (pending_indent != indent_stack[indent_top]) {
                lex_error("inconsistent dedent level");
                if (tok == NAME || tok == STRING)
                    free(saved_lval.sval);
                return LEX_ERROR;
            }
        }
        if (!queue_empty()) {
            queue_push(tok, saved_lval, saved_line, saved_col);
            if (tok == NEWLINE)
                line_has_tokens = false;
            else
                line_has_tokens = true;
            QueuedTok q = queue_pop();
            yylval = q.lval;
            return q.tok;
        }
    }

    if (tok == NEWLINE)
        line_has_tokens = false;
    else
        line_has_tokens = true;
    yylval = saved_lval;
    return tok;
}

static const char *token_name(int tok) {
    switch (tok) {
    case NAME:      return "NAME";
    case STRING:    return "STRING";
    case NUMBER:    return "NUMBER";
    case FLOAT_NUM: return "FLOAT_NUM";
    case IMAG_NUM:  return "IMAG_NUM";
    case NEWLINE:   return "NEWLINE";
    case INDENT:    return "INDENT";
    case DEDENT:    return "DEDENT";
    case ENDMARKER: return "ENDMARKER";
    case LEX_ERROR: return "LEX_ERROR";
    default:
        if (tok >= 32 && tok < 127)
            return "PUNCT";
        return "KEYWORD/OP";
    }
}

static void print_usage(const char *prog) {
    fprintf(stderr,
            "Usage: %s [--ast | --dot | --tokens | --help] [file]\n", prog);
}

int main(int argc, char **argv) {
    bool dump_ast = getenv("PRINT_AST") != NULL;
    bool dump_dot = false;
    bool dump_tokens = false;
    const char *input_path = NULL;

    for (int i = 1; i < argc; i++) {
        if (strcmp(argv[i], "--ast") == 0 || strcmp(argv[i], "-ast") == 0) {
            dump_ast = true;
        } else if (strcmp(argv[i], "--dot") == 0) {
            dump_dot = true;
        } else if (strcmp(argv[i], "--tokens") == 0) {
            dump_tokens = true;
        } else if (strcmp(argv[i], "--help") == 0 ||
                   strcmp(argv[i], "-h") == 0) {
            print_usage(argv[0]);
            return 0;
        } else if (argv[i][0] == '-' && argv[i][1] != '\0') {
            fprintf(stderr, "Unknown option: %s\n", argv[i]);
            print_usage(argv[0]);
            return 2;
        } else if (!input_path) {
            input_path = argv[i];
        } else {
            fprintf(stderr, "Unexpected argument: %s\n", argv[i]);
            print_usage(argv[0]);
            return 2;
        }
    }

    FILE *fp = NULL;
    if (input_path && strcmp(input_path, "-") != 0) {
        fp = fopen(input_path, "r");
        if (!fp) {
            perror(input_path);
            return 1;
        }
        yyin = fp;
        lex_filename = input_path;
    }

    if (dump_tokens) {
        int tok;
        while ((tok = yylex()) != 0) {
            printf("%d:%d\t%s\n", lex_lineno, lex_col, token_name(tok));
            if (tok == NAME || tok == STRING)
                free(yylval.sval);
        }
        if (fp)
            fclose(fp);
        return lex_errors ? 1 : 0;
    }

    int result = yyparse();
    int failed = (result != 0 || lex_errors > 0 || parse_errors > 0);
    if (!failed && parsed_ast != NULL) {
        if (dump_ast)
            ast_print(parsed_ast, 0);
        if (dump_dot)
            ast_print_dot(parsed_ast, stdout);
    }

    ast_free(parsed_ast);
    if (fp)
        fclose(fp);
    return failed ? 1 : 0;
}
