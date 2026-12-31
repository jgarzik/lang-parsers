/*
 * python.l - Portable POSIX lex lexer for Python 3.12
 *
 * Implements:
 * - Portable <BOL> indentation state machine emitting INDENT, DEDENT,
 *   NEWLINE, and ENDMARKER without Flex-only <<EOF>>, input(), or unput().
 * - PEP 701 tokenized f-strings (FSTRING_START, FSTRING_MIDDLE, FSTRING_END)
 *   supporting arbitrary nesting, reused quotes, comments/newlines inside
 *   replacement fields, debug `=`, `!r`/`!s`/`!a`, and nested format specs.
 * - Soft-keyword classification for Python 3.10/3.12 `match`, `case`, and
 *   `type` via a logical-line lookahead buffer in yylex().
 * - Uniform CLI: [--ast | --dot | --tokens | --help] [file]
 */

%{
#include <ctype.h>
#include <stdbool.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include "ast.h"
#include "y.tab.h"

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

static bool line_used_tab = false;
static bool line_used_space = false;

/* Active non-f-string state for EOF error reporting. */
static int string_state = 0;
static int string_start_line = 1;

/* ========== PEP 701 F-String Stack ========== */

typedef enum {
    FCTX_DQ,
    FCTX_SQ,
    FCTX_TDQ,
    FCTX_TSQ,
    FCTX_SPEC
} FStrKind;

typedef struct {
    FStrKind kind;
    int saved_paren_depth;
    int start_line;
    bool is_triple;
} FStrCtx;

#define MAX_FSTR_DEPTH 64
static FStrCtx fstr_stack[MAX_FSTR_DEPTH];
static int fstr_top = -1;

static void fstr_push(FStrKind kind, bool is_triple) {
    if (fstr_top + 1 >= MAX_FSTR_DEPTH) {
        lex_error("f-string nesting depth limit exceeded");
        return;
    }
    fstr_top++;
    fstr_stack[fstr_top].kind = kind;
    fstr_stack[fstr_top].saved_paren_depth = paren_depth;
    fstr_stack[fstr_top].start_line = lex_lineno;
    fstr_stack[fstr_top].is_triple = is_triple;
}

static int fstr_enclosing_is_triple(void) {
    for (int i = fstr_top; i >= 0; i--) {
        if (fstr_stack[i].kind != FCTX_SPEC)
            return fstr_stack[i].is_triple;
    }
    return 0;
}

/* ========== Indentation Token Queue ========== */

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

/* ========== Numeric Literal Helpers (PEP 515 underscores) ========== */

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
%}

/* ========== Substitution Definitions (Python 3.12 Reference 2) ========== */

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

STRPREFIX       ([rRbBuU]|[bB][rR]|[rR][bB])
FSTRPREFIX      ([fF]|[fF][rR]|[rR][fF])

%x BOL STRING_SQ STRING_DQ STRING_TSQ STRING_TDQ
%x FSTR_DQ FSTR_SQ FSTR_TDQ FSTR_TSQ FSTR_SPEC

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

 /* ========== Hard Keywords (Python 3.12 Reference 2.3.1) ========== */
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

 /* ========== PEP 701 F-String Starts (must precede {ID}) ========== */
{FSTRPREFIX}\"\"\" {
                    lex_col += yyleng;
                    fstr_push(FCTX_TDQ, true);
                    BEGIN(FSTR_TDQ);
                    return FSTRING_START;
                }
{FSTRPREFIX}"'''" {
                    lex_col += yyleng;
                    fstr_push(FCTX_TSQ, true);
                    BEGIN(FSTR_TSQ);
                    return FSTRING_START;
                }
{FSTRPREFIX}\"  {
                    lex_col += yyleng;
                    fstr_push(FCTX_DQ, false);
                    BEGIN(FSTR_DQ);
                    return FSTRING_START;
                }
{FSTRPREFIX}\'  {
                    lex_col += yyleng;
                    fstr_push(FCTX_SQ, false);
                    BEGIN(FSTR_SQ);
                    return FSTRING_START;
                }

 /* ========== PEP 701 F-String Bodies ========== */
<FSTR_DQ>\"     {
                    lex_col++;
                    if (fstr_top >= 0) fstr_top--;
                    BEGIN(INITIAL);
                    return FSTRING_END;
                }
<FSTR_DQ>"{"    {
                    lex_col++;
                    paren_depth++;
                    BEGIN(INITIAL);
                    return '{';
                }
<FSTR_DQ>"{{"   { lex_col += 2; yylval.sval = ast_strdup("{"); return FSTRING_MIDDLE; }
<FSTR_DQ>"}}"   { lex_col += 2; yylval.sval = ast_strdup("}"); return FSTRING_MIDDLE; }
<FSTR_DQ>"}"    {
                    lex_col++;
                    lex_error("single '}' is not allowed in f-string");
                    return LEX_ERROR;
                }
<FSTR_DQ>\\(\r\n|\r|\n) { lex_lineno++; lex_col = 1; }
<FSTR_DQ>\\[^{}\r\n] { lex_col += 2; yylval.sval = ast_strdup(yytext); return FSTRING_MIDDLE; }
<FSTR_DQ>\\     { lex_col++; yylval.sval = ast_strdup("\\"); return FSTRING_MIDDLE; }
<FSTR_DQ>\r\n|\r|\n {
                    lex_error("unterminated f-string literal");
                    lex_lineno++;
                    lex_col = 1;
                    if (fstr_top >= 0) fstr_top--;
                    BEGIN(INITIAL);
                    return LEX_ERROR;
                }
<FSTR_DQ>[^\"\\{}\r\n]+ {
                    lex_col += yyleng;
                    yylval.sval = ast_strdup(yytext);
                    return FSTRING_MIDDLE;
                }

<FSTR_SQ>\'     {
                    lex_col++;
                    if (fstr_top >= 0) fstr_top--;
                    BEGIN(INITIAL);
                    return FSTRING_END;
                }
<FSTR_SQ>"{"    {
                    lex_col++;
                    paren_depth++;
                    BEGIN(INITIAL);
                    return '{';
                }
<FSTR_SQ>"{{"   { lex_col += 2; yylval.sval = ast_strdup("{"); return FSTRING_MIDDLE; }
<FSTR_SQ>"}}"   { lex_col += 2; yylval.sval = ast_strdup("}"); return FSTRING_MIDDLE; }
<FSTR_SQ>"}"    {
                    lex_col++;
                    lex_error("single '}' is not allowed in f-string");
                    return LEX_ERROR;
                }
<FSTR_SQ>\\(\r\n|\r|\n) { lex_lineno++; lex_col = 1; }
<FSTR_SQ>\\[^{}\r\n] { lex_col += 2; yylval.sval = ast_strdup(yytext); return FSTRING_MIDDLE; }
<FSTR_SQ>\\     { lex_col++; yylval.sval = ast_strdup("\\"); return FSTRING_MIDDLE; }
<FSTR_SQ>\r\n|\r|\n {
                    lex_error("unterminated f-string literal");
                    lex_lineno++;
                    lex_col = 1;
                    if (fstr_top >= 0) fstr_top--;
                    BEGIN(INITIAL);
                    return LEX_ERROR;
                }
<FSTR_SQ>[^\'\\{}\r\n]+ {
                    lex_col += yyleng;
                    yylval.sval = ast_strdup(yytext);
                    return FSTRING_MIDDLE;
                }

<FSTR_TDQ>\"\"\" {
                    lex_col += 3;
                    if (fstr_top >= 0) fstr_top--;
                    BEGIN(INITIAL);
                    return FSTRING_END;
                }
<FSTR_TDQ>"{"   {
                    lex_col++;
                    paren_depth++;
                    BEGIN(INITIAL);
                    return '{';
                }
<FSTR_TDQ>"{{"  { lex_col += 2; yylval.sval = ast_strdup("{"); return FSTRING_MIDDLE; }
<FSTR_TDQ>"}}"  { lex_col += 2; yylval.sval = ast_strdup("}"); return FSTRING_MIDDLE; }
<FSTR_TDQ>"}"   {
                    lex_col++;
                    lex_error("single '}' is not allowed in f-string");
                    return LEX_ERROR;
                }
<FSTR_TDQ>\\[^{}\r\n] { lex_col += 2; yylval.sval = ast_strdup(yytext); return FSTRING_MIDDLE; }
<FSTR_TDQ>\\    { lex_col++; yylval.sval = ast_strdup("\\"); return FSTRING_MIDDLE; }
<FSTR_TDQ>\r\n|\r|\n {
                    lex_lineno++;
                    lex_col = 1;
                    yylval.sval = ast_strdup("\n");
                    return FSTRING_MIDDLE;
                }
<FSTR_TDQ>[^\"\\{}\r\n]+ {
                    lex_col += yyleng;
                    yylval.sval = ast_strdup(yytext);
                    return FSTRING_MIDDLE;
                }
<FSTR_TDQ>\"    { lex_col++; yylval.sval = ast_strdup("\""); return FSTRING_MIDDLE; }

<FSTR_TSQ>"'''" {
                    lex_col += 3;
                    if (fstr_top >= 0) fstr_top--;
                    BEGIN(INITIAL);
                    return FSTRING_END;
                }
<FSTR_TSQ>"{"   {
                    lex_col++;
                    paren_depth++;
                    BEGIN(INITIAL);
                    return '{';
                }
<FSTR_TSQ>"{{"  { lex_col += 2; yylval.sval = ast_strdup("{"); return FSTRING_MIDDLE; }
<FSTR_TSQ>"}}"  { lex_col += 2; yylval.sval = ast_strdup("}"); return FSTRING_MIDDLE; }
<FSTR_TSQ>"}"   {
                    lex_col++;
                    lex_error("single '}' is not allowed in f-string");
                    return LEX_ERROR;
                }
<FSTR_TSQ>\\[^{}\r\n] { lex_col += 2; yylval.sval = ast_strdup(yytext); return FSTRING_MIDDLE; }
<FSTR_TSQ>\\    { lex_col++; yylval.sval = ast_strdup("\\"); return FSTRING_MIDDLE; }
<FSTR_TSQ>\r\n|\r|\n {
                    lex_lineno++;
                    lex_col = 1;
                    yylval.sval = ast_strdup("\n");
                    return FSTRING_MIDDLE;
                }
<FSTR_TSQ>[^\'\\{}\r\n]+ {
                    lex_col += yyleng;
                    yylval.sval = ast_strdup(yytext);
                    return FSTRING_MIDDLE;
                }
<FSTR_TSQ>\'    { lex_col++; yylval.sval = ast_strdup("'"); return FSTRING_MIDDLE; }

 /* ========== PEP 701 Format Spec Mode (<FSTR_SPEC>) ========== */
<FSTR_SPEC>"{"  {
                    lex_col++;
                    paren_depth++;
                    BEGIN(INITIAL);
                    return '{';
                }
<FSTR_SPEC>"}"  {
                    lex_col++;
                    if (fstr_top >= 0) fstr_top--;
                    if (paren_depth > 0) paren_depth--;
                    if (fstr_top >= 0) {
                        switch (fstr_stack[fstr_top].kind) {
                        case FCTX_DQ:   BEGIN(FSTR_DQ); break;
                        case FCTX_SQ:   BEGIN(FSTR_SQ); break;
                        case FCTX_TDQ:  BEGIN(FSTR_TDQ); break;
                        case FCTX_TSQ:  BEGIN(FSTR_TSQ); break;
                        case FCTX_SPEC: BEGIN(FSTR_SPEC); break;
                        }
                    } else {
                        BEGIN(INITIAL);
                    }
                    return '}';
                }
<FSTR_SPEC>\r\n|\r|\n {
                    lex_lineno++;
                    lex_col = 1;
                    if (!fstr_enclosing_is_triple()) {
                        lex_error("unterminated f-string format spec");
                        BEGIN(INITIAL);
                        return LEX_ERROR;
                    }
                    yylval.sval = ast_strdup("\n");
                    return FSTRING_MIDDLE;
                }
<FSTR_SPEC>[^{}\r\n]+ {
                    lex_col += yyleng;
                    yylval.sval = ast_strdup(yytext);
                    return FSTRING_MIDDLE;
                }

 /* ========== Non-F-String Literals (must precede {ID}) ========== */
{STRPREFIX}?\"\"\" {
                    lex_col += yyleng;
                    string_state = 3;
                    string_start_line = lex_lineno;
                    BEGIN(STRING_TDQ);
                    yymore();
                }
{STRPREFIX}?"'''" {
                    lex_col += yyleng;
                    string_state = 4;
                    string_start_line = lex_lineno;
                    BEGIN(STRING_TSQ);
                    yymore();
                }
{STRPREFIX}?\"  {
                    lex_col += yyleng;
                    string_state = 1;
                    string_start_line = lex_lineno;
                    BEGIN(STRING_DQ);
                    yymore();
                }
{STRPREFIX}?\'  {
                    lex_col += yyleng;
                    string_state = 2;
                    string_start_line = lex_lineno;
                    BEGIN(STRING_SQ);
                    yymore();
                }

<STRING_DQ>\"   {
                    lex_col += yyleng;
                    string_state = 0;
                    BEGIN(INITIAL);
                    yylval.sval = ast_strdup(yytext);
                    return STRING;
                }
<STRING_DQ>\\(\r\n|\r|\n) { lex_lineno++; lex_col = 1; yymore(); }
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
                    yylval.sval = ast_strdup(yytext);
                    return STRING;
                }
<STRING_SQ>\\(\r\n|\r|\n) { lex_lineno++; lex_col = 1; yymore(); }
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
                    yylval.sval = ast_strdup(yytext);
                    return STRING;
                }
<STRING_TDQ>\\. { lex_col += 2; yymore(); }
<STRING_TDQ>\r\n|\r|\n { lex_lineno++; lex_col = 1; yymore(); }
<STRING_TDQ>.   { lex_col++; yymore(); }

<STRING_TSQ>"'''" {
                    lex_col += 3;
                    string_state = 0;
                    BEGIN(INITIAL);
                    yylval.sval = ast_strdup(yytext);
                    return STRING;
                }
<STRING_TSQ>\\. { lex_col += 2; yymore(); }
<STRING_TSQ>\r\n|\r|\n { lex_lineno++; lex_col = 1; yymore(); }
<STRING_TSQ>.   { lex_col++; yymore(); }

 /* ========== Identifiers (PEP 3131 UTF-8) ========== */
{ID}            {
                    lex_col += yyleng;
                    yylval.sval = ast_strdup(yytext);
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
                    if (fstr_top >= 0 &&
                        paren_depth == fstr_stack[fstr_top].saved_paren_depth + 1) {
                        paren_depth--;
                        switch (fstr_stack[fstr_top].kind) {
                        case FCTX_DQ:   BEGIN(FSTR_DQ); break;
                        case FCTX_SQ:   BEGIN(FSTR_SQ); break;
                        case FCTX_TDQ:  BEGIN(FSTR_TDQ); break;
                        case FCTX_TSQ:  BEGIN(FSTR_TSQ); break;
                        case FCTX_SPEC: BEGIN(FSTR_SPEC); break;
                        }
                        return '}';
                    }
                    paren_depth--;
                    return '}';
                }

":"             {
                    lex_col++;
                    if (fstr_top >= 0 &&
                        paren_depth == fstr_stack[fstr_top].saved_paren_depth + 1) {
                        fstr_push(FCTX_SPEC, fstr_enclosing_is_triple() != 0);
                        BEGIN(FSTR_SPEC);
                    }
                    return ':';
                }

[+\-*/%@&|^~<>=,;!.] {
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

/* ========== Layer 1: Indentation & EOF Token Synthesizer ========== */

static QueuedTok next_indented_tok(void) {
    QueuedTok out;
    memset(&out, 0, sizeof(out));

    if (!queue_empty())
        return queue_pop();

    int tok = yylex_raw();
    YYSTYPE saved_lval = yylval;
    int saved_line = lex_lineno;
    int saved_col = lex_col;
    YYSTYPE zero_lval;
    memset(&zero_lval, 0, sizeof(zero_lval));

    if (tok == 0) {
        if (eof_flushed)
            return out;
        eof_flushed = true;

        if (string_state != 0 || fstr_top >= 0) {
            int line = (fstr_top >= 0)
                ? fstr_stack[fstr_top].start_line : string_start_line;
            lex_errors++;
            fprintf(stderr, "%s:%d:1: error: unterminated string at EOF\n",
                    lex_filename, line);
            out.tok = LEX_ERROR;
            out.lineno = line;
            out.col = 1;
            return out;
        }
        if (paren_depth > 0) {
            lex_error("unclosed bracket at EOF");
            out.tok = LEX_ERROR;
            out.lineno = saved_line;
            out.col = saved_col;
            return out;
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
        return queue_pop();
    }

    if (have_pending_indent) {
        have_pending_indent = false;
        if (pending_indent > indent_stack[indent_top]) {
            if (indent_top + 1 >= MAX_INDENT) {
                lex_error("indentation depth limit exceeded");
                out.tok = LEX_ERROR;
                out.lineno = saved_line;
                out.col = saved_col;
                return out;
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
                out.tok = LEX_ERROR;
                out.lineno = saved_line;
                out.col = saved_col;
                return out;
            }
        }
        if (!queue_empty()) {
            queue_push(tok, saved_lval, saved_line, saved_col);
            line_has_tokens = (tok != NEWLINE);
            return queue_pop();
        }
    }

    line_has_tokens = (tok != NEWLINE);
    out.tok = tok;
    out.lval = saved_lval;
    out.lineno = saved_line;
    out.col = saved_col;
    return out;
}

/* ========== Layer 2: Soft-Keyword Classifier (match / case / type) ========== */

static QueuedTok *la_buf = NULL;
static size_t la_head = 0;
static size_t la_tail = 0;
static size_t la_cap = 0;

static void la_push(QueuedTok q) {
    if (la_tail == la_cap) {
        if (la_head > 0) {
            size_t count = la_tail - la_head;
            memmove(la_buf, la_buf + la_head, count * sizeof(QueuedTok));
            la_head = 0;
            la_tail = count;
        }
        if (la_tail == la_cap) {
            la_cap = la_cap ? la_cap * 2 : 64;
            la_buf = (QueuedTok *)realloc(la_buf, la_cap * sizeof(QueuedTok));
            if (!la_buf) {
                fprintf(stderr, "Out of memory\n");
                exit(1);
            }
        }
    }
    la_buf[la_tail++] = q;
}

static size_t la_count(void) {
    return la_tail - la_head;
}

static QueuedTok la_peek(size_t idx) {
    while (la_count() <= idx) {
        QueuedTok q = next_indented_tok();
        la_push(q);
        if (q.tok == 0 || q.tok == ENDMARKER)
            break;
    }
    if (la_head + idx >= la_tail) {
        QueuedTok empty;
        memset(&empty, 0, sizeof(empty));
        return empty;
    }
    return la_buf[la_head + idx];
}

static QueuedTok la_pop(void) {
    if (la_count() == 0)
        return next_indented_tok();
    QueuedTok q = la_buf[la_head++];
    if (la_head == la_tail) {
        la_head = 0;
        la_tail = 0;
    }
    return q;
}

static void la_free(void) {
    free(la_buf);
    la_buf = NULL;
    la_head = 0;
    la_tail = 0;
    la_cap = 0;
}

static bool is_augassign_tok(int tok) {
    switch (tok) {
    case PLUSEQ: case MINUSEQ: case STAREQ: case SLASHEQ:
    case PERCENTEQ: case AMPEQ: case BAREQ: case CARETEQ:
    case LSHIFTEQ: case RSHIFTEQ: case STARSTAREQ:
    case SLASHSLASHEQ: case ATEQ:
        return true;
    default:
        return false;
    }
}

static bool at_line_start = true;
static bool at_stmt_start = true;
static int emit_paren_depth = 0;
static int emit_indent_depth = 0;
static int match_indent_stack[MAX_INDENT];
static int match_indent_top = 0;
static bool pending_match_indent = false;

static bool lookahead_is_match_header(void) {
    QueuedTok first = la_peek(0);
    if (first.tok == 0 || first.tok == NEWLINE || first.tok == ';' ||
        first.tok == ':' || first.tok == '=' || is_augassign_tok(first.tok)) {
        return false;
    }
    int last_tok = first.tok;
    for (size_t i = 0; ; i++) {
        QueuedTok q = la_peek(i);
        if (q.tok == NEWLINE)
            return last_tok == ':';
        if (q.tok == 0 || q.tok == ENDMARKER || q.tok == LEX_ERROR)
            return false;
        last_tok = q.tok;
    }
}

int yylex(void) {
    QueuedTok q = la_pop();

    if (q.tok == NAME && q.lval.sval != NULL) {
        if (at_stmt_start && strcmp(q.lval.sval, "type") == 0) {
            QueuedTok t1 = la_peek(0);
            QueuedTok t2 = la_peek(1);
            if (t1.tok == NAME && (t2.tok == '=' || t2.tok == '[')) {
                q.tok = KW_TYPE;
            }
        } else if (at_line_start && strcmp(q.lval.sval, "match") == 0) {
            if (lookahead_is_match_header()) {
                q.tok = KW_MATCH;
                pending_match_indent = true;
            }
        } else if (at_line_start && strcmp(q.lval.sval, "case") == 0 &&
                   match_indent_top > 0 &&
                   emit_indent_depth ==
                       match_indent_stack[match_indent_top - 1]) {
            q.tok = KW_CASE;
        }
    }

    if (q.tok == '(' || q.tok == '[' || q.tok == '{') {
        emit_paren_depth++;
    } else if (q.tok == ')' || q.tok == ']' || q.tok == '}') {
        if (emit_paren_depth > 0)
            emit_paren_depth--;
    }

    if (q.tok == INDENT) {
        emit_indent_depth++;
        if (pending_match_indent) {
            if (match_indent_top < MAX_INDENT)
                match_indent_stack[match_indent_top++] = emit_indent_depth;
            pending_match_indent = false;
        }
        at_line_start = true;
        at_stmt_start = true;
    } else if (q.tok == DEDENT) {
        if (emit_indent_depth > 0)
            emit_indent_depth--;
        while (match_indent_top > 0 &&
               emit_indent_depth < match_indent_stack[match_indent_top - 1]) {
            match_indent_top--;
        }
        at_line_start = true;
        at_stmt_start = true;
    } else if (q.tok == NEWLINE) {
        at_line_start = true;
        at_stmt_start = true;
    } else if (q.tok == ';') {
        at_line_start = false;
        at_stmt_start = true;
    } else if (q.tok == ':' && emit_paren_depth == 0) {
        at_line_start = false;
        at_stmt_start = true;
    } else {
        at_line_start = false;
        at_stmt_start = false;
    }

    yylval = q.lval;
    lex_lineno = q.lineno;
    lex_col = q.col;
    return q.tok;
}

static const char *token_name(int tok) {
    switch (tok) {
    case NAME:           return "NAME";
    case STRING:         return "STRING";
    case FSTRING_START:  return "FSTRING_START";
    case FSTRING_MIDDLE: return "FSTRING_MIDDLE";
    case FSTRING_END:    return "FSTRING_END";
    case NUMBER:         return "NUMBER";
    case FLOAT_NUM:      return "FLOAT_NUM";
    case IMAG_NUM:       return "IMAG_NUM";
    case NEWLINE:        return "NEWLINE";
    case INDENT:         return "INDENT";
    case DEDENT:         return "DEDENT";
    case ENDMARKER:      return "ENDMARKER";
    case KW_MATCH:       return "KW_MATCH";
    case KW_CASE:        return "KW_CASE";
    case KW_TYPE:        return "KW_TYPE";
    case LEX_ERROR:      return "LEX_ERROR";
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
        }
        la_free();
        ast_free_all();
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

    la_free();
    ast_free(parsed_ast);
    if (fp)
        fclose(fp);
    return failed ? 1 : 0;
}
