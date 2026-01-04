/*
 * c.l - POSIX lex lexer for C99 syntax
 *
 * This lexer demonstrates POSIX lex features including:
 * - %{ %} C code in definitions section
 * - {name} substitution definitions
 * - Exclusive start conditions (%x) for strings and comments
 * - yymore() for string accumulation
 *
 * Usage: lex c.l && yacc -d c.y && cc lex.yy.c y.tab.c ast.c -o parser
 */

%{
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include "ast.h"
#include "y.tab.h"

/* Forward declaration for parser */
extern int yyparse(void);

/* ========== Line Tracking ========== */
int yylineno = 1;

/* ========== String Buffer ========== */
static char string_buf[4096];
static char *string_buf_ptr;

/* ========== Universal Character Name Processing ========== */
static int parse_ucn(const char *s) {
    /* s points to \uXXXX or \UXXXXXXXX */
    int val = 0;
    int i = 2; /* skip \u or \U */
    int len = (s[1] == 'u') ? 4 : 8;
    for (int j = 0; j < len && s[i]; j++, i++) {
        val *= 16;
        if (s[i] >= '0' && s[i] <= '9')
            val += s[i] - '0';
        else if (s[i] >= 'a' && s[i] <= 'f')
            val += s[i] - 'a' + 10;
        else if (s[i] >= 'A' && s[i] <= 'F')
            val += s[i] - 'A' + 10;
    }
    return val;
}

/* Encode a Unicode code point as UTF-8, appending to buffer.
 * Returns pointer to next position in buffer. */
static char *encode_utf8(char *buf, int codepoint) {
    if (codepoint < 0x80) {
        *buf++ = codepoint;
    } else if (codepoint < 0x800) {
        *buf++ = 0xC0 | (codepoint >> 6);
        *buf++ = 0x80 | (codepoint & 0x3F);
    } else if (codepoint < 0x10000) {
        *buf++ = 0xE0 | (codepoint >> 12);
        *buf++ = 0x80 | ((codepoint >> 6) & 0x3F);
        *buf++ = 0x80 | (codepoint & 0x3F);
    } else {
        *buf++ = 0xF0 | (codepoint >> 18);
        *buf++ = 0x80 | ((codepoint >> 12) & 0x3F);
        *buf++ = 0x80 | ((codepoint >> 6) & 0x3F);
        *buf++ = 0x80 | (codepoint & 0x3F);
    }
    return buf;
}

/* ========== Character Escape Processing ========== */
static int parse_escape_char(const char *s) {
    if (s[0] != '\\') return s[0];
    switch (s[1]) {
        case 'a': return '\a';
        case 'b': return '\b';
        case 'f': return '\f';
        case 'n': return '\n';
        case 'r': return '\r';
        case 't': return '\t';
        case 'v': return '\v';
        case '\\': return '\\';
        case '\'': return '\'';
        case '"': return '"';
        case '?': return '?';
        case '0': case '1': case '2': case '3':
        case '4': case '5': case '6': case '7': {
            /* Octal escape */
            int val = 0;
            int i = 1;
            while (i <= 3 && s[i] >= '0' && s[i] <= '7') {
                val = val * 8 + (s[i] - '0');
                i++;
            }
            return val;
        }
        case 'x': {
            /* Hex escape */
            int val = 0;
            int i = 2;
            while (s[i]) {
                if (s[i] >= '0' && s[i] <= '9')
                    val = val * 16 + (s[i] - '0');
                else if (s[i] >= 'a' && s[i] <= 'f')
                    val = val * 16 + (s[i] - 'a' + 10);
                else if (s[i] >= 'A' && s[i] <= 'F')
                    val = val * 16 + (s[i] - 'A' + 10);
                else
                    break;
                i++;
            }
            return val;
        }
        default: return s[1];
    }
}

%}

/* ========== Substitution Definitions ========== */
DIGIT           [0-9]
NONZERODIGIT    [1-9]
HEXDIGIT        [0-9a-fA-F]
OCTDIGIT        [0-7]
LETTER          [a-zA-Z_]

/* Universal Character Names (C99 6.4.3) */
UCN4            \\u{HEXDIGIT}{4}
UCN8            \\U{HEXDIGIT}{8}

/* Identifier - includes UCNs per C99 */
ID              ({LETTER}|{UCN4}|{UCN8})({LETTER}|{DIGIT}|{UCN4}|{UCN8})*

/* Integer literals */
DECINTEGER      {NONZERODIGIT}{DIGIT}*|"0"
HEXINTEGER      "0"[xX]{HEXDIGIT}+
OCTINTEGER      "0"{OCTDIGIT}+

/* Integer suffixes */
INTSUFFIX       ([uU]([lL]|[lL][lL])?|([lL]|[lL][lL])[uU]?)

/* Float literals */
EXPONENT        [eE][+-]?{DIGIT}+
HEXEXPONENT     [pP][+-]?{DIGIT}+
POINTFLOAT      ({DIGIT}*"."{DIGIT}+|{DIGIT}+".")
FLOATNUMBER     {POINTFLOAT}{EXPONENT}?|{DIGIT}+{EXPONENT}
HEXFLOAT        "0"[xX]({HEXDIGIT}*"."{HEXDIGIT}+|{HEXDIGIT}+"."|{HEXDIGIT}+){HEXEXPONENT}

/* Float suffixes */
FLOATSUFFIX     [fFlL]

/* ========== Start Conditions ========== */
%x STRING_LIT CHAR_LIT BLOCK_COMMENT

/* ========== Options ========== */
%option noinput nounput

%%

 /* ========== Keywords ========== */
"auto"          { return KW_AUTO; }
"break"         { return KW_BREAK; }
"case"          { return KW_CASE; }
"char"          { return KW_CHAR; }
"const"         { return KW_CONST; }
"continue"      { return KW_CONTINUE; }
"default"       { return KW_DEFAULT; }
"do"            { return KW_DO; }
"double"        { return KW_DOUBLE; }
"else"          { return KW_ELSE; }
"enum"          { return KW_ENUM; }
"extern"        { return KW_EXTERN; }
"float"         { return KW_FLOAT; }
"for"           { return KW_FOR; }
"goto"          { return KW_GOTO; }
"if"            { return KW_IF; }
"inline"        { return KW_INLINE; }
"int"           { return KW_INT; }
"long"          { return KW_LONG; }
"register"      { return KW_REGISTER; }
"restrict"      { return KW_RESTRICT; }
"return"        { return KW_RETURN; }
"short"         { return KW_SHORT; }
"signed"        { return KW_SIGNED; }
"sizeof"        { return KW_SIZEOF; }
"static"        { return KW_STATIC; }
"struct"        { return KW_STRUCT; }
"switch"        { return KW_SWITCH; }
"typedef"       { return KW_TYPEDEF; }
"union"         { return KW_UNION; }
"unsigned"      { return KW_UNSIGNED; }
"void"          { return KW_VOID; }
"volatile"      { return KW_VOLATILE; }
"while"         { return KW_WHILE; }
"_Bool"         { return KW_BOOL; }
"_Complex"      { return KW_COMPLEX; }
"_Imaginary"    { return KW_IMAGINARY; }

 /* ========== Identifiers ========== */
{ID}            { yylval.sval = strdup(yytext); return IDENTIFIER; }

 /* ========== Number Literals ========== */
{HEXFLOAT}{FLOATSUFFIX}?    { yylval.dval = strtod(yytext, NULL); return FLOAT_CONSTANT; }
{FLOATNUMBER}{FLOATSUFFIX}? { yylval.dval = strtod(yytext, NULL); return FLOAT_CONSTANT; }
{HEXINTEGER}{INTSUFFIX}?    { yylval.ival = strtoll(yytext, NULL, 16); return INTEGER_CONSTANT; }
{OCTINTEGER}{INTSUFFIX}?    { yylval.ival = strtoll(yytext, NULL, 8); return INTEGER_CONSTANT; }
{DECINTEGER}{INTSUFFIX}?    { yylval.ival = strtoll(yytext, NULL, 10); return INTEGER_CONSTANT; }

 /* ========== Multi-character Operators ========== */
"..."           { return ELLIPSIS; }
"<<="           { return LEFT_ASSIGN; }
">>="           { return RIGHT_ASSIGN; }
"+="            { return ADD_ASSIGN; }
"-="            { return SUB_ASSIGN; }
"*="            { return MUL_ASSIGN; }
"/="            { return DIV_ASSIGN; }
"%="            { return MOD_ASSIGN; }
"&="            { return AND_ASSIGN; }
"^="            { return XOR_ASSIGN; }
"|="            { return OR_ASSIGN; }
"<<"            { return LEFT_OP; }
">>"            { return RIGHT_OP; }
"<="            { return LE_OP; }
">="            { return GE_OP; }
"=="            { return EQ_OP; }
"!="            { return NE_OP; }
"&&"            { return AND_OP; }
"||"            { return OR_OP; }
"++"            { return INC_OP; }
"--"            { return DEC_OP; }
"->"            { return PTR_OP; }

 /* ========== Single-character Operators ========== */
"+"             { return '+'; }
"-"             { return '-'; }
"*"             { return '*'; }
"/"             { return '/'; }
"%"             { return '%'; }
"&"             { return '&'; }
"|"             { return '|'; }
"^"             { return '^'; }
"~"             { return '~'; }
"!"             { return '!'; }
"<"             { return '<'; }
">"             { return '>'; }
"="             { return '='; }
"."             { return '.'; }

 /* ========== Digraphs (C99 alternative tokens) ========== */
"<%"            { return '{'; }
"%>"            { return '}'; }
"<:"            { return '['; }
":>"            { return ']'; }

 /* ========== Punctuation ========== */
"("             { return '('; }
")"             { return ')'; }
"["             { return '['; }
"]"             { return ']'; }
"{"             { return '{'; }
"}"             { return '}'; }
","             { return ','; }
";"             { return ';'; }
":"             { return ':'; }
"?"             { return '?'; }

 /* ========== String Literals ========== */
L?\"            { string_buf_ptr = string_buf; BEGIN(STRING_LIT); }

<STRING_LIT>\"  {
                    BEGIN(INITIAL);
                    *string_buf_ptr = '\0';
                    yylval.sval = strdup(string_buf);
                    return STRING_LITERAL;
                }
<STRING_LIT>\\[abfnrtv\\'?] {
                    *string_buf_ptr++ = parse_escape_char(yytext);
                }
<STRING_LIT>\\\" {
                    *string_buf_ptr++ = '"';
                }
<STRING_LIT>\\[0-7]{1,3} {
                    *string_buf_ptr++ = parse_escape_char(yytext);
                }
<STRING_LIT>\\x{HEXDIGIT}+ {
                    *string_buf_ptr++ = parse_escape_char(yytext);
                }
<STRING_LIT>\\u{HEXDIGIT}{4} {
                    string_buf_ptr = encode_utf8(string_buf_ptr, parse_ucn(yytext));
                }
<STRING_LIT>\\U{HEXDIGIT}{8} {
                    string_buf_ptr = encode_utf8(string_buf_ptr, parse_ucn(yytext));
                }
<STRING_LIT>\\\n { yylineno++; /* Line continuation */ }
<STRING_LIT>\n  { yylineno++; fprintf(stderr, "Error: newline in string at line %d\n", yylineno); }
<STRING_LIT>.   { *string_buf_ptr++ = yytext[0]; }

 /* ========== Character Literals ========== */
L?\'            { string_buf_ptr = string_buf; BEGIN(CHAR_LIT); }

<CHAR_LIT>\'    {
                    BEGIN(INITIAL);
                    *string_buf_ptr = '\0';
                    if (string_buf[0] == '\\') {
                        /* Check for UCN escapes */
                        if (string_buf[1] == 'u' || string_buf[1] == 'U') {
                            yylval.ival = parse_ucn(string_buf);
                        } else {
                            yylval.ival = parse_escape_char(string_buf);
                        }
                    } else {
                        yylval.ival = (unsigned char)string_buf[0];
                    }
                    return CHAR_CONSTANT;
                }
<CHAR_LIT>\\[abfnrtv\\'?] {
                    strcpy(string_buf_ptr, yytext);
                    string_buf_ptr += strlen(yytext);
                }
<CHAR_LIT>\\\" {
                    strcpy(string_buf_ptr, yytext);
                    string_buf_ptr += strlen(yytext);
                }
<CHAR_LIT>\\[0-7]{1,3} {
                    strcpy(string_buf_ptr, yytext);
                    string_buf_ptr += strlen(yytext);
                }
<CHAR_LIT>\\x{HEXDIGIT}+ {
                    strcpy(string_buf_ptr, yytext);
                    string_buf_ptr += strlen(yytext);
                }
<CHAR_LIT>\\u{HEXDIGIT}{4} {
                    strcpy(string_buf_ptr, yytext);
                    string_buf_ptr += strlen(yytext);
                }
<CHAR_LIT>\\U{HEXDIGIT}{8} {
                    strcpy(string_buf_ptr, yytext);
                    string_buf_ptr += strlen(yytext);
                }
<CHAR_LIT>\n    { yylineno++; fprintf(stderr, "Error: newline in character constant at line %d\n", yylineno); }
<CHAR_LIT>.     { *string_buf_ptr++ = yytext[0]; }

 /* ========== Comments ========== */
 /* C++ style line comment */
"//".*          { /* Skip to end of line */ }

 /* C style block comment */
"/*"            { BEGIN(BLOCK_COMMENT); }
<BLOCK_COMMENT>"*/" { BEGIN(INITIAL); }
<BLOCK_COMMENT>\n   { yylineno++; }
<BLOCK_COMMENT>.    { /* Skip */ }

 /* ========== Whitespace ========== */
[ \t\f\v]+      { /* Skip whitespace */ }
\n              { yylineno++; }

 /* ========== Default - Unrecognized Character ========== */
.               { fprintf(stderr, "Unrecognized character: '%c' at line %d\n", yytext[0], yylineno); }

%%

/* Required by POSIX lex */
int yywrap(void) {
    return 1;
}

/* Main function - calls parser */
extern AstNode *parsed_ast;

int main(int argc, char **argv) {
    int result = yyparse();
    if (result == 0 && parsed_ast != NULL) {
        /* Print AST if -ast flag given, or env var set */
        if ((argc > 1 && strcmp(argv[1], "-ast") == 0) ||
            getenv("PRINT_AST") != NULL) {
            ast_print(parsed_ast, 0);
        }
    }
    return result;
}
