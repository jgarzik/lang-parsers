/*
 * js.l - POSIX lex scanner for JavaScript ES5.1
 *
 * This scanner includes integrated ASI (Automatic Semicolon Insertion) logic.
 * The yylex() function wraps the raw scanning with ASI injection.
 */

%{
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include "y.tab.h"
#include "ast.h"

/* Line number tracking - POSIX lex doesn't provide this */
int yylineno = 1;

/* Goal state for regex vs division disambiguation */
typedef enum { GOAL_DIV, GOAL_REGEXP } LexGoal;
LexGoal g_goal = GOAL_REGEXP;

/* Line terminator flag for ASI */
int g_saw_line_terminator = 0;

/* String buffer for string/regex accumulation */
static char string_buf[4096];
static char *string_ptr;

/* Helper function declarations */
static int scan_regexp(void);
static void string_append(char c);
static void string_append_str(const char *s);
static char *string_finish(void);
static int parse_hex_escape(const char *s, int len);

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

    /* Reset line terminator flag at start of each token scan */
    g_saw_line_terminator = 0;

    /* Whitespace - track line terminators */
[ \t\f\v]+          { /* skip horizontal whitespace */ }
\r\n                { g_saw_line_terminator = 1; yylineno++; }
\r                  { g_saw_line_terminator = 1; yylineno++; }
\n                  { g_saw_line_terminator = 1; yylineno++; }

    /* Single-line comment - use start condition */
"//"                { BEGIN(LINE_COMMENT); }
<LINE_COMMENT>\r\n  { g_saw_line_terminator = 1; yylineno++; BEGIN(INITIAL); }
<LINE_COMMENT>\r    { g_saw_line_terminator = 1; yylineno++; BEGIN(INITIAL); }
<LINE_COMMENT>\n    { g_saw_line_terminator = 1; yylineno++; BEGIN(INITIAL); }
<LINE_COMMENT>.     { /* skip comment content */ }
<LINE_COMMENT><<EOF>> { BEGIN(INITIAL); }

    /* Block comment - use start condition */
"/*"                { BEGIN(BLOCK_COMMENT); }
<BLOCK_COMMENT>"*/" { BEGIN(INITIAL); }
<BLOCK_COMMENT>\r\n { g_saw_line_terminator = 1; yylineno++; }
<BLOCK_COMMENT>\r   { g_saw_line_terminator = 1; yylineno++; }
<BLOCK_COMMENT>\n   { g_saw_line_terminator = 1; yylineno++; }
<BLOCK_COMMENT>.    { /* skip comment content */ }
<BLOCK_COMMENT><<EOF>> { fprintf(stderr, "Error: unterminated block comment at line %d\n", yylineno); exit(1); }

    /* Keywords - ES5.1 */
"break"             { return TOK_BREAK; }
"case"              { g_goal = GOAL_REGEXP; return TOK_CASE; }
"catch"             { return TOK_CATCH; }
"continue"          { return TOK_CONTINUE; }
"debugger"          { return TOK_DEBUGGER; }
"default"           { return TOK_DEFAULT; }
"delete"            { g_goal = GOAL_REGEXP; return TOK_DELETE; }
"do"                { return TOK_DO; }
"else"              { return TOK_ELSE; }
"finally"           { return TOK_FINALLY; }
"for"               { return TOK_FOR; }
"function"          { return TOK_FUNCTION; }
"if"                { return TOK_IF; }
"in"                { return TOK_IN; }
"instanceof"        { return TOK_INSTANCEOF; }
"new"               { g_goal = GOAL_REGEXP; return TOK_NEW; }
"return"            { g_goal = GOAL_REGEXP; return TOK_RETURN; }
"switch"            { return TOK_SWITCH; }
"this"              { g_goal = GOAL_DIV; return TOK_THIS; }
"throw"             { g_goal = GOAL_REGEXP; return TOK_THROW; }
"try"               { return TOK_TRY; }
"typeof"            { g_goal = GOAL_REGEXP; return TOK_TYPEOF; }
"var"               { return TOK_VAR; }
"void"              { g_goal = GOAL_REGEXP; return TOK_VOID; }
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
"null"              { g_goal = GOAL_DIV; return TOK_NULL; }
"true"              { yylval.ival = 1; g_goal = GOAL_DIV; return TOK_TRUE; }
"false"             { yylval.ival = 0; g_goal = GOAL_DIV; return TOK_FALSE; }

    /* Identifier */
{IDENT}             { yylval.sval = strdup(yytext); g_goal = GOAL_DIV; return TOK_IDENT; }

    /* Numeric literals */
0[xX]{HEXDIG}+      { yylval.dval = strtod(yytext, NULL); g_goal = GOAL_DIV; return TOK_NUM; }
{DIGIT}+{EXPONENT}  { yylval.dval = strtod(yytext, NULL); g_goal = GOAL_DIV; return TOK_NUM; }
{DIGIT}+\.{DIGIT}*{EXPONENT}?   { yylval.dval = strtod(yytext, NULL); g_goal = GOAL_DIV; return TOK_NUM; }
{DIGIT}*\.{DIGIT}+{EXPONENT}?   { yylval.dval = strtod(yytext, NULL); g_goal = GOAL_DIV; return TOK_NUM; }
{DIGIT}+            { yylval.dval = strtod(yytext, NULL); g_goal = GOAL_DIV; return TOK_NUM; }

    /* String literals - single quote */
\'                  { string_ptr = string_buf; BEGIN(STRING_SQ); }
<STRING_SQ>\'       { yylval.sval = string_finish(); BEGIN(INITIAL); g_goal = GOAL_DIV; return TOK_STR; }
<STRING_SQ>\r|\n    { fprintf(stderr, "Error: unterminated string at line %d\n", yylineno); exit(1); }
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
<STRING_SQ>\\u{HEXDIG}{4}   { string_append(parse_hex_escape(yytext+2, 4)); }
<STRING_SQ>\\\r\n   { yylineno++; /* line continuation */ }
<STRING_SQ>\\\r     { yylineno++; /* line continuation */ }
<STRING_SQ>\\\n     { yylineno++; /* line continuation */ }
<STRING_SQ>\\.      { string_append(yytext[1]); }
<STRING_SQ>[^\'\\\r\n]+  { string_append_str(yytext); }

    /* String literals - double quote */
\"                  { string_ptr = string_buf; BEGIN(STRING_DQ); }
<STRING_DQ>\"       { yylval.sval = string_finish(); BEGIN(INITIAL); g_goal = GOAL_DIV; return TOK_STR; }
<STRING_DQ>\r|\n    { fprintf(stderr, "Error: unterminated string at line %d\n", yylineno); exit(1); }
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
<STRING_DQ>\\u{HEXDIG}{4}   { string_append(parse_hex_escape(yytext+2, 4)); }
<STRING_DQ>\\\r\n   { yylineno++; /* line continuation */ }
<STRING_DQ>\\\r     { yylineno++; /* line continuation */ }
<STRING_DQ>\\\n     { yylineno++; /* line continuation */ }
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
"++"                { g_goal = GOAL_DIV; return TOK_INC; }
"--"                { g_goal = GOAL_DIV; return TOK_DEC; }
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
"{"                 { g_goal = GOAL_REGEXP; return '{'; }
"}"                 { g_goal = GOAL_DIV; return '}'; }
"("                 { g_goal = GOAL_REGEXP; return '('; }
")"                 { g_goal = GOAL_DIV; return ')'; }
"["                 { g_goal = GOAL_REGEXP; return '['; }
"]"                 { g_goal = GOAL_DIV; return ']'; }
";"                 { g_goal = GOAL_REGEXP; return ';'; }
","                 { g_goal = GOAL_REGEXP; return ','; }
"."                 { return '.'; }
":"                 { g_goal = GOAL_REGEXP; return ':'; }
"?"                 { g_goal = GOAL_REGEXP; return '?'; }
"+"                 { g_goal = GOAL_REGEXP; return '+'; }
"-"                 { g_goal = GOAL_REGEXP; return '-'; }
"*"                 { g_goal = GOAL_REGEXP; return '*'; }
"%"                 { g_goal = GOAL_REGEXP; return '%'; }
"<"                 { g_goal = GOAL_REGEXP; return '<'; }
">"                 { g_goal = GOAL_REGEXP; return '>'; }
"="                 { g_goal = GOAL_REGEXP; return '='; }
"!"                 { g_goal = GOAL_REGEXP; return '!'; }
"~"                 { g_goal = GOAL_REGEXP; return '~'; }
"&"                 { g_goal = GOAL_REGEXP; return '&'; }
"|"                 { g_goal = GOAL_REGEXP; return '|'; }
"^"                 { g_goal = GOAL_REGEXP; return '^'; }

    /* Catch-all for unexpected characters */
.                   { fprintf(stderr, "Unexpected character '%c' at line %d\n", yytext[0], yylineno); }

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
                fprintf(stderr, "Error: unterminated regexp at line %d\n", yylineno);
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
            fprintf(stderr, "Error: unterminated regexp at line %d\n", yylineno);
            exit(1);
        } else {
            string_append(c);
        }
    }

    char *pattern = string_finish();

    /* Now scan flags [gimy]* (ES5.1: g, i, m) */
    string_ptr = string_buf;
    while ((c = input()) != EOF) {
        if ((c >= 'a' && c <= 'z') || (c >= 'A' && c <= 'Z')) {
            string_append(c);
        } else {
            /* Put back the non-flag character */
            unput(c);
            break;
        }
    }

    char *flags = string_finish();

    yylval.regexp.pattern = pattern;
    yylval.regexp.flags = flags;
    g_goal = GOAL_DIV;
    return TOK_REGEXP;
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
