/*
 * js.l - POSIX lex scanner for JavaScript ES5.1
 *
 * This is the raw scanner (yylex_raw). The actual yylex() is provided by
 * js_shim.c which wraps this scanner to implement ASI and goal state management.
 */

%{
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include "y.tab.h"
#include "ast.h"

/* Rename generated scanner function to yylex_raw */
#define yylex yylex_raw

/* Line number tracking - POSIX lex doesn't provide this */
int lex_lineno = 1;

/* Goal state for regex vs division - defined in js_shim.c */
typedef enum { GOAL_DIV, GOAL_REGEXP } LexGoal;
extern LexGoal g_goal;

/* Line terminator flag for ASI - defined in js_shim.c */
extern int g_saw_line_terminator;

/* String buffer for string/regex accumulation */
static char string_buf[4096];
static char *string_ptr;

/* Helper function declarations */
static int scan_regexp(void);
static void string_append(char c);
static void string_append_str(const char *s);
static char *string_finish(void);
static int parse_hex_escape(const char *s, int len);
static int is_ident_start(int c);
static int is_ident_continue(int c);
static int is_hex_digit(int c);
static void scan_ident_continuation(void);
static int scan_ident_with_escapes(int first_char);
static int scan_ident_maybe_escape(const char *prefix);

%}

/* Start conditions */
%x STRING_SQ STRING_DQ
%x LINE_COMMENT BLOCK_COMMENT

/* Substitution definitions */
DIGIT       [0-9]
HEXDIG      [0-9A-Fa-f]
LETTER      [A-Za-z_$]
IDENT       {LETTER}({LETTER}|{DIGIT})*
EXPONENT    [eE][+-]?{DIGIT}+

%%

    /* Note: g_saw_line_terminator is reset by the shim after reading it,
     * not here in the lexer. The lexer only SETS the flag when newlines
     * are seen; the shim clears it after processing. */

    /* Whitespace - track line terminators */
[ \t\f\v]+          { /* skip horizontal whitespace */ }
\r\n                { g_saw_line_terminator = 1; lex_lineno++; }
\r                  { g_saw_line_terminator = 1; lex_lineno++; }
\n                  { g_saw_line_terminator = 1; lex_lineno++; }

    /* Single-line comment - use start condition */
"//"                { BEGIN(LINE_COMMENT); }
<LINE_COMMENT>\r\n  { g_saw_line_terminator = 1; lex_lineno++; BEGIN(INITIAL); }
<LINE_COMMENT>\r    { g_saw_line_terminator = 1; lex_lineno++; BEGIN(INITIAL); }
<LINE_COMMENT>\n    { g_saw_line_terminator = 1; lex_lineno++; BEGIN(INITIAL); }
<LINE_COMMENT>.     { /* skip comment content */ }
<LINE_COMMENT><<EOF>> { BEGIN(INITIAL); }

    /* Block comment - use start condition */
"/*"                { BEGIN(BLOCK_COMMENT); }
<BLOCK_COMMENT>"*/" { BEGIN(INITIAL); }
<BLOCK_COMMENT>\r\n { g_saw_line_terminator = 1; lex_lineno++; }
<BLOCK_COMMENT>\r   { g_saw_line_terminator = 1; lex_lineno++; }
<BLOCK_COMMENT>\n   { g_saw_line_terminator = 1; lex_lineno++; }
<BLOCK_COMMENT>.    { /* skip comment content */ }
<BLOCK_COMMENT><<EOF>> { fprintf(stderr, "Error: unterminated block comment at line %d\n", lex_lineno); exit(1); }

    /* Keywords - ES5.1 */
"break"             { return TOK_BREAK; }
"case"              { return TOK_CASE; }
"catch"             { return TOK_CATCH; }
"continue"          { return TOK_CONTINUE; }
"debugger"          { return TOK_DEBUGGER; }
"default"           { return TOK_DEFAULT; }
"delete"            { return TOK_DELETE; }
"do"                { return TOK_DO; }
"else"              { return TOK_ELSE; }
"finally"           { return TOK_FINALLY; }
"for"               { return TOK_FOR; }
"function"          { return TOK_FUNCTION; }
"if"                { return TOK_IF; }
"in"                { return TOK_IN; }
"instanceof"        { return TOK_INSTANCEOF; }
"new"               { return TOK_NEW; }
"return"            { return TOK_RETURN; }
"switch"            { return TOK_SWITCH; }
"this"              { return TOK_THIS; }
"throw"             { return TOK_THROW; }
"try"               { return TOK_TRY; }
"typeof"            { return TOK_TYPEOF; }
"var"               { return TOK_VAR; }
"void"              { return TOK_VOID; }
"while"             { return TOK_WHILE; }
"with"              { return TOK_WITH; }

    /* Reserved words (future) - treat as keywords for error reporting */
"class"             { return TOK_CLASS; }
"const"             { return TOK_CONST; }
"enum"              { return TOK_ENUM; }
"export"            { return TOK_EXPORT; }
"extends"           { return TOK_EXTENDS; }
"import"            { return TOK_IMPORT; }
"super"             { return TOK_SUPER; }

    /* Literals */
"null"              { return TOK_NULL; }
"true"              { yylval.ival = 1; return TOK_TRUE; }
"false"             { yylval.ival = 0; return TOK_FALSE; }

    /* Identifier - check for Unicode escape continuation */
{IDENT}             { return scan_ident_maybe_escape(yytext); }

    /* Identifier starting with Unicode escape \uXXXX */
\\u{HEXDIG}{4}      {
                        int code_point = parse_hex_escape(yytext + 2, 4);
                        if (is_ident_start(code_point)) {
                            return scan_ident_with_escapes(code_point);
                        }
                        fprintf(stderr, "Invalid Unicode escape in identifier at line %d\n", lex_lineno);
                    }

    /* Numeric literals */
0[xX]{HEXDIG}+      { yylval.dval = strtod(yytext, NULL); return TOK_NUM; }
0[0-7]+             { yylval.dval = (double)strtol(yytext, NULL, 8); return TOK_NUM; }  /* Octal */
{DIGIT}+{EXPONENT}  { yylval.dval = strtod(yytext, NULL); return TOK_NUM; }
{DIGIT}+\.{DIGIT}*{EXPONENT}?   { yylval.dval = strtod(yytext, NULL); return TOK_NUM; }
{DIGIT}*\.{DIGIT}+{EXPONENT}?   { yylval.dval = strtod(yytext, NULL); return TOK_NUM; }
{DIGIT}+            { yylval.dval = strtod(yytext, NULL); return TOK_NUM; }

    /* String literals - single quote */
\'                  { string_ptr = string_buf; BEGIN(STRING_SQ); }
<STRING_SQ>\'       { yylval.sval = string_finish(); BEGIN(INITIAL); return TOK_STR; }
<STRING_SQ>\r|\n    { fprintf(stderr, "Error: unterminated string at line %d\n", lex_lineno); exit(1); }
<STRING_SQ>\\n      { string_append('\n'); }
<STRING_SQ>\\r      { string_append('\r'); }
<STRING_SQ>\\t      { string_append('\t'); }
<STRING_SQ>\\b      { string_append('\b'); }
<STRING_SQ>\\f      { string_append('\f'); }
<STRING_SQ>\\v      { string_append('\v'); }
<STRING_SQ>\\0      { string_append('\0'); }
<STRING_SQ>\\\'     { string_append('\''); }
<STRING_SQ>\\\"     { string_append('"'); }
<STRING_SQ>\\\\     { string_append('\\'); }
<STRING_SQ>\\x{HEXDIG}{2}   { string_append(parse_hex_escape(yytext+2, 2)); }
<STRING_SQ>\\[0-7]{1,3}    { string_append((int)strtol(yytext+1, NULL, 8)); }  /* Octal escape */
<STRING_SQ>\\u{HEXDIG}{4}   { string_append(parse_hex_escape(yytext+2, 4)); }
<STRING_SQ>\\\r\n   { lex_lineno++; /* line continuation */ }
<STRING_SQ>\\\r     { lex_lineno++; /* line continuation */ }
<STRING_SQ>\\\n     { lex_lineno++; /* line continuation */ }
<STRING_SQ>\\.      { string_append(yytext[1]); }
<STRING_SQ>[^\'\\\r\n]+  { string_append_str(yytext); }

    /* String literals - double quote */
\"                  { string_ptr = string_buf; BEGIN(STRING_DQ); }
<STRING_DQ>\"       { yylval.sval = string_finish(); BEGIN(INITIAL); return TOK_STR; }
<STRING_DQ>\r|\n    { fprintf(stderr, "Error: unterminated string at line %d\n", lex_lineno); exit(1); }
<STRING_DQ>\\n      { string_append('\n'); }
<STRING_DQ>\\r      { string_append('\r'); }
<STRING_DQ>\\t      { string_append('\t'); }
<STRING_DQ>\\b      { string_append('\b'); }
<STRING_DQ>\\f      { string_append('\f'); }
<STRING_DQ>\\v      { string_append('\v'); }
<STRING_DQ>\\0      { string_append('\0'); }
<STRING_DQ>\\\'     { string_append('\''); }
<STRING_DQ>\\\"     { string_append('"'); }
<STRING_DQ>\\\\     { string_append('\\'); }
<STRING_DQ>\\x{HEXDIG}{2}   { string_append(parse_hex_escape(yytext+2, 2)); }
<STRING_DQ>\\[0-7]{1,3}    { string_append((int)strtol(yytext+1, NULL, 8)); }  /* Octal escape */
<STRING_DQ>\\u{HEXDIG}{4}   { string_append(parse_hex_escape(yytext+2, 4)); }
<STRING_DQ>\\\r\n   { lex_lineno++; /* line continuation */ }
<STRING_DQ>\\\r     { lex_lineno++; /* line continuation */ }
<STRING_DQ>\\\n     { lex_lineno++; /* line continuation */ }
<STRING_DQ>\\.      { string_append(yytext[1]); }
<STRING_DQ>[^\"\\\r\n]+  { string_append_str(yytext); }

    /* Multi-character operators - longest match first */
">>>="|">>>="       { return TOK_USHR_ASSIGN; }
">>>"               { return TOK_USHR; }
">>="               { return TOK_SHR_ASSIGN; }
">>"                { return TOK_SHR; }
"<<="               { return TOK_SHL_ASSIGN; }
"<<"                { return TOK_SHL; }
"<="                { return TOK_LE; }
">="                { return TOK_GE; }
"==="               { return TOK_EQEQEQ; }
"!=="               { return TOK_NEQEQ; }
"=="                { return TOK_EQEQ; }
"!="                { return TOK_NEQ; }
"&&"                { return TOK_ANDAND; }
"||"                { return TOK_OROR; }
"++"                { return TOK_INC; }
"--"                { return TOK_DEC; }
"+="                { return TOK_ADD_ASSIGN; }
"-="                { return TOK_SUB_ASSIGN; }
"*="                { return TOK_MUL_ASSIGN; }
"/="                {
                        /* /= could be start of regex or div-assign */
                        if (g_goal == GOAL_REGEXP) {
                            /* Put back '=' and scan as regex starting with / */
                            unput('=');
                            return scan_regexp();
                        }
                        return TOK_DIV_ASSIGN;
                    }
"%="                { return TOK_MOD_ASSIGN; }
"&="                { return TOK_AND_ASSIGN; }
"|="                { return TOK_OR_ASSIGN; }
"^="                { return TOK_XOR_ASSIGN; }

    /* Division or regex - dispatch based on goal */
    /* NOTE: Comments have separate rules above (longest match wins) */
"/"                 {
                        if (g_goal == GOAL_REGEXP) {
                            return scan_regexp();
                        }
                        return '/';
                    }

    /* Single-character punctuators */
"{"                 { return '{'; }
"}"                 { return '}'; }
"("                 { return '('; }
")"                 { return ')'; }
"["                 { return '['; }
"]"                 { return ']'; }
";"                 { return ';'; }
","                 { return ','; }
"."                 { return '.'; }
":"                 { return ':'; }
"?"                 { return '?'; }
"+"                 { return '+'; }
"-"                 { return '-'; }
"*"                 { return '*'; }
"%"                 { return '%'; }
"<"                 { return '<'; }
">"                 { return '>'; }
"="                 { return '='; }
"!"                 { return '!'; }
"~"                 { return '~'; }
"&"                 { return '&'; }
"|"                 { return '|'; }
"^"                 { return '^'; }

    /* Catch-all for unexpected characters */
.                   { fprintf(stderr, "Unexpected character '%c' at line %d\n", yytext[0], lex_lineno); }

%%

int yywrap(void) { return 1; }

/* String buffer helpers */
static void string_append(char c)
{
    if (string_ptr < string_buf + sizeof(string_buf) - 1) {
        *string_ptr++ = c;
    }
}

static void string_append_str(const char *s)
{
    while (*s && string_ptr < string_buf + sizeof(string_buf) - 1) {
        *string_ptr++ = *s++;
    }
}

static char *string_finish(void)
{
    *string_ptr = '\0';
    return strdup(string_buf);
}

/* Parse hex escape (\xNN or \uNNNN) */
static int parse_hex_escape(const char *s, int len)
{
    int val = 0;
    for (int i = 0; i < len; i++) {
        val *= 16;
        char c = s[i];
        if (c >= '0' && c <= '9') val += c - '0';
        else if (c >= 'a' && c <= 'f') val += c - 'a' + 10;
        else if (c >= 'A' && c <= 'F') val += c - 'A' + 10;
    }
    return val;
}

/* Helper: check if character is valid identifier start */
static int is_ident_start(int c)
{
    return (c >= 'a' && c <= 'z') || (c >= 'A' && c <= 'Z') || c == '_' || c == '$';
}

/* Helper: check if character is valid identifier continue */
static int is_ident_continue(int c)
{
    return is_ident_start(c) || (c >= '0' && c <= '9');
}

/* Helper: check if character is hex digit */
static int is_hex_digit(int c)
{
    return (c >= '0' && c <= '9') || (c >= 'a' && c <= 'f') || (c >= 'A' && c <= 'F');
}

/*
 * Continue scanning identifier with possible Unicode escapes
 * The string buffer should already be initialized with any prefix
 */
static void scan_ident_continuation(void)
{
    int c;

    while (1) {
        c = input();
        if (c == EOF) break;

        if (c == '\\') {
            /* Could be \uXXXX escape */
            int c2 = input();
            if (c2 == 'u') {
                /* Read 4 hex digits */
                char hex[5] = {0};
                int valid = 1;
                for (int i = 0; i < 4; i++) {
                    hex[i] = input();
                    if (!is_hex_digit(hex[i])) {
                        valid = 0;
                        break;
                    }
                }
                if (valid) {
                    int code_point = parse_hex_escape(hex, 4);
                    /* Check if valid identifier continue */
                    if (is_ident_continue(code_point)) {
                        string_append(code_point);
                        continue;
                    }
                }
                /* Invalid escape - put back what we read and stop */
                for (int i = 3; i >= 0; i--) if (hex[i]) unput(hex[i]);
                unput(c2);
                unput(c);
                break;
            } else {
                /* Not \u - put back and stop */
                unput(c2);
                unput(c);
                break;
            }
        } else if (is_ident_continue(c)) {
            string_append(c);
        } else {
            /* End of identifier - put back */
            unput(c);
            break;
        }
    }
}

/*
 * Hand-coded identifier scanner with Unicode escape support
 * Called when we see \u at the start of an identifier
 * first_char is the already-decoded first character (from \uXXXX)
 */
static int scan_ident_with_escapes(int first_char)
{
    string_ptr = string_buf;
    string_append(first_char);
    scan_ident_continuation();
    yylval.sval = string_finish();
    return TOK_IDENT;
}

/*
 * Check if identifier continues with escape and scan if so
 * prefix is the already-matched identifier text
 */
static int scan_ident_maybe_escape(const char *prefix)
{
    int c = input();

    if (c == '\\') {
        /* Might be \uXXXX - peek at next char */
        int c2 = input();
        if (c2 == 'u') {
            /* Could be Unicode escape - put back and let continuation handle it */
            unput(c2);
            unput(c);
            /* Copy prefix to buffer and continue scanning */
            string_ptr = string_buf;
            string_append_str(prefix);
            scan_ident_continuation();
            yylval.sval = string_finish();
            return TOK_IDENT;
        }
        /* Not \u - put back both */
        unput(c2);
        unput(c);
    } else if (c != EOF) {
        unput(c);
    }

    /* No escape follows - return prefix as-is */
    yylval.sval = strdup(prefix);
    return TOK_IDENT;
}

/*
 * Hand-coded regex scanner
 * Called when g_goal == GOAL_REGEXP and we see /
 */
static int scan_regexp(void)
{
    int c;
    int in_class = 0;

    string_ptr = string_buf;

    while ((c = input()) != EOF) {
        if (c == '\\') {
            /* Escape sequence - take next char literally */
            string_append(c);
            c = input();
            if (c == EOF || c == '\n' || c == '\r') {
                fprintf(stderr, "Error: unterminated regexp at line %d\n", lex_lineno);
                exit(1);
            }
            string_append(c);
        } else if (c == '[') {
            /* Start character class */
            in_class = 1;
            string_append(c);
        } else if (c == ']' && in_class) {
            /* End character class */
            in_class = 0;
            string_append(c);
        } else if (c == '/' && !in_class) {
            /* End of pattern */
            break;
        } else if (c == '\n' || c == '\r') {
            fprintf(stderr, "Error: unterminated regexp at line %d\n", lex_lineno);
            exit(1);
        } else {
            string_append(c);
        }
    }

    char *pattern = string_finish();

    /* Scan and validate flags (ES5.1: g, i, m only, no duplicates) */
    string_ptr = string_buf;
    int has_g = 0, has_i = 0, has_m = 0;

    while ((c = input()) != EOF) {
        if (c == 'g') {
            if (has_g) {
                fprintf(stderr, "Error: duplicate 'g' flag in regexp at line %d\n", lex_lineno);
                exit(1);
            }
            has_g = 1;
            string_append(c);
        } else if (c == 'i') {
            if (has_i) {
                fprintf(stderr, "Error: duplicate 'i' flag in regexp at line %d\n", lex_lineno);
                exit(1);
            }
            has_i = 1;
            string_append(c);
        } else if (c == 'm') {
            if (has_m) {
                fprintf(stderr, "Error: duplicate 'm' flag in regexp at line %d\n", lex_lineno);
                exit(1);
            }
            has_m = 1;
            string_append(c);
        } else if ((c >= 'a' && c <= 'z') || (c >= 'A' && c <= 'Z')) {
            fprintf(stderr, "Error: invalid regexp flag '%c' at line %d\n", c, lex_lineno);
            exit(1);
        } else {
            /* Put back the non-flag character */
            unput(c);
            break;
        }
    }

    char *flags = string_finish();

    yylval.regexp.pattern = pattern;
    yylval.regexp.flags = flags;
    return TOK_REGEXP;
}

/* Parser entry point and AST root */
extern int yyparse(void);
extern AstNode *parse_result;
int print_ast = 0;

int main(int argc, char **argv)
{
    /* Check for -ast flag */
    for (int i = 1; i < argc; i++) {
        if (strcmp(argv[i], "-ast") == 0) {
            print_ast = 1;
        }
    }

    /* Also check environment variable */
    if (getenv("PRINT_AST")) {
        print_ast = 1;
    }

    int result = yyparse();

    if (result == 0 && parse_result) {
        if (print_ast) {
            ast_print(parse_result, 0);
        }
        printf("Parse successful.\n");
    } else {
        printf("Parse failed.\n");
    }

    return result;
}
