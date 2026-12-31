/*
 * c.l - Portable POSIX lex lexer for ISO/IEC 9899:1999 (C99)
 *
 * Features:
 * - Dynamic growable string/char literal buffer (no fixed-buffer overflow)
 * - Scoped typedef-name lookup via symtab_is_typedef() (C99 6.7.7)
 * - C99 hex floats, digraphs, universal character names (6.4.3), line
 *   splicing, and #line / # preprocessor markers
 * - Uniform CLI: [--ast | --dot | --tokens | --help] [file]
 */

%{
#include <ctype.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include "ast.h"
#include "y.tab.h"

extern int yyparse(void);
extern AstNode *parsed_ast;
extern int parse_errors;

/* ========== Location & Error Tracking ========== */

int lex_lineno = 1;
int lex_col = 1;
const char *lex_filename = "<stdin>";
int lex_errors = 0;

/* Track active exclusive state so yywrap() catches unterminated tokens. */
enum LexStateKind {
    LSTATE_INIT = 0,
    LSTATE_STRING,
    LSTATE_CHAR,
    LSTATE_COMMENT
};
static int lex_state = LSTATE_INIT;
static int lex_state_start_line = 1;

static void lex_error(const char *msg) {
    lex_errors++;
    fprintf(stderr, "%s:%d:%d: error: %s\n",
            lex_filename, lex_lineno, lex_col, msg);
}

static void advance_col(const char *s) {
    for (; *s; s++) {
        if (*s == '\n') {
            lex_lineno++;
            lex_col = 1;
        } else {
            lex_col++;
        }
    }
}

/* ========== Growable String Buffer ========== */

static char *sbuf = NULL;
static size_t sbuf_len = 0;
static size_t sbuf_cap = 0;

static void sbuf_reset(void) {
    if (!sbuf) {
        sbuf_cap = 256;
        sbuf = (char *)malloc(sbuf_cap);
        if (!sbuf) {
            fprintf(stderr, "Out of memory\n");
            exit(1);
        }
    }
    sbuf_len = 0;
    sbuf[0] = '\0';
}

static void sbuf_push(char c) {
    if (sbuf_len + 2 >= sbuf_cap) {
        sbuf_cap = sbuf_cap ? sbuf_cap * 2 : 256;
        char *nb = (char *)realloc(sbuf, sbuf_cap);
        if (!nb) {
            fprintf(stderr, "Out of memory\n");
            exit(1);
        }
        sbuf = nb;
    }
    sbuf[sbuf_len++] = c;
    sbuf[sbuf_len] = '\0';
}

static void sbuf_free(void) {
    free(sbuf);
    sbuf = NULL;
    sbuf_len = 0;
    sbuf_cap = 0;
}

/* ========== Universal Character Name Validation (C99 6.4.3) ========== */

static int parse_hex_digit(char c) {
    if (c >= '0' && c <= '9') return c - '0';
    if (c >= 'a' && c <= 'f') return c - 'a' + 10;
    if (c >= 'A' && c <= 'F') return c - 'A' + 10;
    return -1;
}

static unsigned int parse_ucn(const char *s, bool *valid) {
    unsigned int val = 0;
    int len = (s[1] == 'u') ? 4 : 8;
    for (int i = 0; i < len; i++) {
        int d = parse_hex_digit(s[2 + i]);
        if (d < 0) {
            *valid = false;
            return 0;
        }
        val = (val << 4) | (unsigned int)d;
    }
    /* C99 6.4.3p2: disallow < 0xA0 (except $, @, `), surrogates, > 10FFFF */
    if ((val < 0x00A0u && val != 0x0024u && val != 0x0040u && val != 0x0060u) ||
        (val >= 0xD800u && val <= 0xDFFFu) ||
        val > 0x10FFFFu) {
        *valid = false;
        return 0;
    }
    *valid = true;
    return val;
}

static bool validate_ident_ucns(const char *s) {
    for (size_t i = 0; s[i]; i++) {
        if (s[i] == '\\' && (s[i + 1] == 'u' || s[i + 1] == 'U')) {
            bool ok = false;
            parse_ucn(s + i, &ok);
            if (!ok)
                return false;
            i += (s[i + 1] == 'u') ? 5 : 9;
        }
    }
    return true;
}

static void sbuf_push_utf8(unsigned int cp) {
    if (cp < 0x80u) {
        sbuf_push((char)cp);
    } else if (cp < 0x800u) {
        sbuf_push((char)(0xC0u | (cp >> 6)));
        sbuf_push((char)(0x80u | (cp & 0x3Fu)));
    } else if (cp < 0x10000u) {
        sbuf_push((char)(0xE0u | (cp >> 12)));
        sbuf_push((char)(0x80u | ((cp >> 6) & 0x3Fu)));
        sbuf_push((char)(0x80u | (cp & 0x3Fu)));
    } else {
        sbuf_push((char)(0xF0u | (cp >> 18)));
        sbuf_push((char)(0x80u | ((cp >> 12) & 0x3Fu)));
        sbuf_push((char)(0x80u | ((cp >> 6) & 0x3Fu)));
        sbuf_push((char)(0x80u | (cp & 0x3Fu)));
    }
}

/* ========== Escape Processing (C99 6.4.4.4) ========== */

static int parse_escape_char(const char *s) {
    if (s[0] != '\\')
        return (unsigned char)s[0];
    switch (s[1]) {
    case 'a':  return '\a';
    case 'b':  return '\b';
    case 'f':  return '\f';
    case 'n':  return '\n';
    case 'r':  return '\r';
    case 't':  return '\t';
    case 'v':  return '\v';
    case '\\': return '\\';
    case '\'': return '\'';
    case '"':  return '"';
    case '?':  return '?';
    case '0': case '1': case '2': case '3':
    case '4': case '5': case '6': case '7': {
        unsigned int val = 0;
        for (int i = 1; i <= 3 && s[i] >= '0' && s[i] <= '7'; i++)
            val = (val << 3) | (unsigned int)(s[i] - '0');
        return (int)(val & 0xFFu);
    }
    case 'x': {
        unsigned int val = 0;
        for (int i = 2; s[i]; i++) {
            int d = parse_hex_digit(s[i]);
            if (d < 0)
                break;
            val = ((val << 4) | (unsigned int)d) & 0xFFu;
        }
        return (int)val;
    }
    default:
        return (unsigned char)s[1];
    }
}

/* Handle GCC/cpp line markers (`# 123 "file.c"` or `#line 123`). */
static void handle_line_directive(const char *line) {
    const char *p = line + 1;
    while (*p == ' ' || *p == '\t')
        p++;
    if (strncmp(p, "line", 4) == 0 && (p[4] == ' ' || p[4] == '\t'))
        p += 4;
    while (*p == ' ' || *p == '\t')
        p++;
    if (isdigit((unsigned char)*p)) {
        long num = strtol(p, NULL, 10);
        if (num > 0)
            lex_lineno = (int)num - 1;
    }
}
%}

/* ========== Substitution Definitions (C99 6.4) ========== */

DIGIT           [0-9]
NONZERODIGIT    [1-9]
HEXDIGIT        [0-9a-fA-F]
OCTDIGIT        [0-7]
LETTER          [a-zA-Z_]

UCN4            \\u{HEXDIGIT}{4}
UCN8            \\U{HEXDIGIT}{8}
ID              ({LETTER}|{UCN4}|{UCN8})({LETTER}|{DIGIT}|{UCN4}|{UCN8})*

DECINTEGER      {NONZERODIGIT}{DIGIT}*|"0"
HEXINTEGER      "0"[xX]{HEXDIGIT}+
OCTINTEGER      "0"{OCTDIGIT}+
INTSUFFIX       ([uU](ll|LL|[lL])?|(ll|LL|[lL])[uU]?)

EXPONENT        [eE][+-]?{DIGIT}+
HEXEXPONENT     [pP][+-]?{DIGIT}+
POINTFLOAT      ({DIGIT}*"."{DIGIT}+|{DIGIT}+".")
FLOATNUMBER     {POINTFLOAT}{EXPONENT}?|{DIGIT}+{EXPONENT}
HEXFLOAT        "0"[xX]({HEXDIGIT}*"."{HEXDIGIT}+|{HEXDIGIT}+"."|{HEXDIGIT}+){HEXEXPONENT}
FLOATSUFFIX     [fFlL]

%x STRING_LIT CHAR_LIT BLOCK_COMMENT

%%

 /* ========== Preprocessor Line Markers / Directives ========== */
^[ \t]*"#"[^\n]* {
                    handle_line_directive(yytext);
                    lex_col += (int)yyleng;
                }

 /* ========== Line Splicing (C99 5.1.1.2 Phase 2) ========== */
\\\r?\n         { lex_lineno++; lex_col = 1; }

 /* ========== Keywords (C99 6.4.1) ========== */
"auto"          { lex_col += yyleng; return KW_AUTO; }
"break"         { lex_col += yyleng; return KW_BREAK; }
"case"          { lex_col += yyleng; return KW_CASE; }
"char"          { lex_col += yyleng; return KW_CHAR; }
"const"         { lex_col += yyleng; return KW_CONST; }
"continue"      { lex_col += yyleng; return KW_CONTINUE; }
"default"       { lex_col += yyleng; return KW_DEFAULT; }
"do"            { lex_col += yyleng; return KW_DO; }
"double"        { lex_col += yyleng; return KW_DOUBLE; }
"else"          { lex_col += yyleng; return KW_ELSE; }
"enum"          { lex_col += yyleng; return KW_ENUM; }
"extern"        { lex_col += yyleng; return KW_EXTERN; }
"float"         { lex_col += yyleng; return KW_FLOAT; }
"for"           { lex_col += yyleng; return KW_FOR; }
"goto"          { lex_col += yyleng; return KW_GOTO; }
"if"            { lex_col += yyleng; return KW_IF; }
"inline"        { lex_col += yyleng; return KW_INLINE; }
"int"           { lex_col += yyleng; return KW_INT; }
"long"          { lex_col += yyleng; return KW_LONG; }
"register"      { lex_col += yyleng; return KW_REGISTER; }
"restrict"      { lex_col += yyleng; return KW_RESTRICT; }
"return"        { lex_col += yyleng; return KW_RETURN; }
"short"         { lex_col += yyleng; return KW_SHORT; }
"signed"        { lex_col += yyleng; return KW_SIGNED; }
"sizeof"        { lex_col += yyleng; return KW_SIZEOF; }
"static"        { lex_col += yyleng; return KW_STATIC; }
"struct"        { lex_col += yyleng; return KW_STRUCT; }
"switch"        { lex_col += yyleng; return KW_SWITCH; }
"typedef"       { lex_col += yyleng; return KW_TYPEDEF; }
"union"         { lex_col += yyleng; return KW_UNION; }
"unsigned"      { lex_col += yyleng; return KW_UNSIGNED; }
"void"          { lex_col += yyleng; return KW_VOID; }
"volatile"      { lex_col += yyleng; return KW_VOLATILE; }
"while"         { lex_col += yyleng; return KW_WHILE; }
"_Bool"         { lex_col += yyleng; return KW_BOOL; }
"_Complex"      { lex_col += yyleng; return KW_COMPLEX; }
"_Imaginary"    { lex_col += yyleng; return KW_IMAGINARY; }

 /* ========== Identifiers & Typedef Names (C99 6.4.2 / 6.7.7) ========== */
{ID}            {
                    lex_col += yyleng;
                    if (!validate_ident_ucns(yytext)) {
                        lex_error("invalid universal character name");
                        return LEX_ERROR;
                    }
                    yylval.sval = strdup(yytext);
                    if (symtab_is_typedef(yytext))
                        return TYPEDEF_NAME;
                    return IDENTIFIER;
                }

 /* ========== Numeric Constants (C99 6.4.4.1 / 6.4.4.2) ========== */
{HEXFLOAT}{FLOATSUFFIX}? {
                    lex_col += yyleng;
                    yylval.dval = strtod(yytext, NULL);
                    return FLOAT_CONSTANT;
                }
{FLOATNUMBER}{FLOATSUFFIX}? {
                    lex_col += yyleng;
                    yylval.dval = strtod(yytext, NULL);
                    return FLOAT_CONSTANT;
                }
{HEXINTEGER}{INTSUFFIX}? {
                    lex_col += yyleng;
                    yylval.uval = strtoull(yytext, NULL, 16);
                    return INTEGER_CONSTANT;
                }
{OCTINTEGER}{INTSUFFIX}? {
                    lex_col += yyleng;
                    yylval.uval = strtoull(yytext, NULL, 8);
                    return INTEGER_CONSTANT;
                }
{DECINTEGER}{INTSUFFIX}? {
                    lex_col += yyleng;
                    yylval.uval = strtoull(yytext, NULL, 10);
                    return INTEGER_CONSTANT;
                }
 /* Reject malformed pp-numbers (e.g. 08, 1lL, 0x1.8 without p-exp) */
{DIGIT}({DIGIT}|{LETTER}|".")* {
                    lex_error("invalid numeric constant");
                    lex_col += yyleng;
                    return LEX_ERROR;
                }

 /* ========== Multi-character Punctuators (C99 6.4.6) ========== */
"..."           { lex_col += yyleng; return ELLIPSIS; }
"<<="           { lex_col += yyleng; return LEFT_ASSIGN; }
">>="           { lex_col += yyleng; return RIGHT_ASSIGN; }
"+="            { lex_col += yyleng; return ADD_ASSIGN; }
"-="            { lex_col += yyleng; return SUB_ASSIGN; }
"*="            { lex_col += yyleng; return MUL_ASSIGN; }
"/="            { lex_col += yyleng; return DIV_ASSIGN; }
"%="            { lex_col += yyleng; return MOD_ASSIGN; }
"&="            { lex_col += yyleng; return AND_ASSIGN; }
"^="            { lex_col += yyleng; return XOR_ASSIGN; }
"|="            { lex_col += yyleng; return OR_ASSIGN; }
"<<"            { lex_col += yyleng; return LEFT_OP; }
">>"            { lex_col += yyleng; return RIGHT_OP; }
"<="            { lex_col += yyleng; return LE_OP; }
">="            { lex_col += yyleng; return GE_OP; }
"=="            { lex_col += yyleng; return EQ_OP; }
"!="            { lex_col += yyleng; return NE_OP; }
"&&"            { lex_col += yyleng; return AND_OP; }
"||"            { lex_col += yyleng; return OR_OP; }
"++"            { lex_col += yyleng; return INC_OP; }
"--"            { lex_col += yyleng; return DEC_OP; }
"->"            { lex_col += yyleng; return PTR_OP; }

 /* ========== Digraphs (C99 6.4.6p3) ========== */
"<%"            { lex_col += yyleng; return '{'; }
"%>"            { lex_col += yyleng; return '}'; }
"<:"            { lex_col += yyleng; return '['; }
":>"            { lex_col += yyleng; return ']'; }

 /* ========== Single-character Operators & Punctuation ========== */
[+\-*/%&|^~!<>=.()\[\]{},;:?] {
                    lex_col += yyleng;
                    return (unsigned char)yytext[0];
                }

 /* ========== String Literals (C99 6.4.5) ========== */
L?\"            {
                    lex_col += yyleng;
                    sbuf_reset();
                    lex_state = LSTATE_STRING;
                    lex_state_start_line = lex_lineno;
                    BEGIN(STRING_LIT);
                }

<STRING_LIT>\"  {
                    lex_col += yyleng;
                    lex_state = LSTATE_INIT;
                    BEGIN(INITIAL);
                    yylval.sval = strdup(sbuf ? sbuf : "");
                    return STRING_LITERAL;
                }
<STRING_LIT>\\[abfnrtv\\'?"] {
                    lex_col += yyleng;
                    sbuf_push((char)parse_escape_char(yytext));
                }
<STRING_LIT>\\[0-7]{1,3} {
                    lex_col += yyleng;
                    sbuf_push((char)parse_escape_char(yytext));
                }
<STRING_LIT>\\x{HEXDIGIT}+ {
                    lex_col += yyleng;
                    sbuf_push((char)parse_escape_char(yytext));
                }
<STRING_LIT>\\u{HEXDIGIT}{4}|\\U{HEXDIGIT}{8} {
                    bool ok = false;
                    unsigned int cp = parse_ucn(yytext, &ok);
                    lex_col += yyleng;
                    if (!ok) {
                        lex_error("invalid universal character name in string");
                        lex_state = LSTATE_INIT;
                        BEGIN(INITIAL);
                        return LEX_ERROR;
                    }
                    sbuf_push_utf8(cp);
                }
<STRING_LIT>\\\r?\n {
                    lex_lineno++;
                    lex_col = 1;
                }
<STRING_LIT>\r?\n {
                    lex_error("unterminated string literal");
                    lex_lineno++;
                    lex_col = 1;
                    lex_state = LSTATE_INIT;
                    BEGIN(INITIAL);
                    return LEX_ERROR;
                }
<STRING_LIT>.   {
                    lex_col += yyleng;
                    sbuf_push(yytext[0]);
                }

 /* ========== Character Constants (C99 6.4.4.4) ========== */
L?\'            {
                    lex_col += yyleng;
                    sbuf_reset();
                    lex_state = LSTATE_CHAR;
                    lex_state_start_line = lex_lineno;
                    BEGIN(CHAR_LIT);
                }

<CHAR_LIT>\'    {
                    lex_col += yyleng;
                    lex_state = LSTATE_INIT;
                    BEGIN(INITIAL);
                    if (sbuf_len == 0) {
                        lex_error("empty character constant");
                        return LEX_ERROR;
                    }
                    if (sbuf[0] == '\\') {
                        if (sbuf[1] == 'u' || sbuf[1] == 'U') {
                            bool ok = false;
                            unsigned int cp = parse_ucn(sbuf, &ok);
                            if (!ok) {
                                lex_error("invalid UCN in character constant");
                                return LEX_ERROR;
                            }
                            yylval.cval = (int)cp;
                        } else {
                            yylval.cval = parse_escape_char(sbuf);
                        }
                    } else {
                        yylval.cval = (unsigned char)sbuf[0];
                    }
                    return CHAR_CONSTANT;
                }
<CHAR_LIT>\\[abfnrtv\\'?"]|\\[0-7]{1,3}|\\x{HEXDIGIT}+|\\u{HEXDIGIT}{4}|\\U{HEXDIGIT}{8} {
                    lex_col += yyleng;
                    for (int i = 0; i < yyleng; i++)
                        sbuf_push(yytext[i]);
                }
<CHAR_LIT>\\\r?\n {
                    lex_lineno++;
                    lex_col = 1;
                }
<CHAR_LIT>\r?\n {
                    lex_error("unterminated character constant");
                    lex_lineno++;
                    lex_col = 1;
                    lex_state = LSTATE_INIT;
                    BEGIN(INITIAL);
                    return LEX_ERROR;
                }
<CHAR_LIT>.     {
                    lex_col += yyleng;
                    sbuf_push(yytext[0]);
                }

 /* ========== Comments (C99 6.4.9) ========== */
"//"([^\n\\]|\\[^\n]|\\\r?\n)* {
                    advance_col(yytext);
                }

"/*"            {
                    lex_col += yyleng;
                    lex_state = LSTATE_COMMENT;
                    lex_state_start_line = lex_lineno;
                    BEGIN(BLOCK_COMMENT);
                }
<BLOCK_COMMENT>"*/" {
                    lex_col += yyleng;
                    lex_state = LSTATE_INIT;
                    BEGIN(INITIAL);
                }
<BLOCK_COMMENT>\r?\n {
                    lex_lineno++;
                    lex_col = 1;
                }
<BLOCK_COMMENT>. {
                    lex_col += yyleng;
                }

 /* ========== Whitespace ========== */
[ \t\f\v\r]+    { lex_col += yyleng; }
\n              { lex_lineno++; lex_col = 1; }

 /* ========== Unrecognized Character ========== */
.               {
                    lex_error("unexpected character");
                    lex_col += yyleng;
                    return LEX_ERROR;
                }

%%

int yywrap(void) {
    if (lex_state == LSTATE_STRING) {
        lex_errors++;
        fprintf(stderr, "%s:%d:1: error: unterminated string literal at EOF\n",
                lex_filename, lex_state_start_line);
    } else if (lex_state == LSTATE_CHAR) {
        lex_errors++;
        fprintf(stderr,
                "%s:%d:1: error: unterminated character constant at EOF\n",
                lex_filename, lex_state_start_line);
    } else if (lex_state == LSTATE_COMMENT) {
        lex_errors++;
        fprintf(stderr, "%s:%d:1: error: unterminated block comment at EOF\n",
                lex_filename, lex_state_start_line);
    }
    return 1;
}

static const char *token_name(int tok) {
    switch (tok) {
    case IDENTIFIER:       return "IDENTIFIER";
    case TYPEDEF_NAME:     return "TYPEDEF_NAME";
    case INTEGER_CONSTANT: return "INTEGER_CONSTANT";
    case FLOAT_CONSTANT:   return "FLOAT_CONSTANT";
    case CHAR_CONSTANT:    return "CHAR_CONSTANT";
    case STRING_LITERAL:   return "STRING_LITERAL";
    case LEX_ERROR:        return "LEX_ERROR";
    case ELLIPSIS:         return "ELLIPSIS";
    case PTR_OP:           return "PTR_OP";
    case INC_OP:           return "INC_OP";
    case DEC_OP:           return "DEC_OP";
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
            printf("%d:%d\t%s\t%s\n",
                   lex_lineno, lex_col, token_name(tok), yytext);
            if (tok == IDENTIFIER || tok == TYPEDEF_NAME ||
                tok == STRING_LITERAL) {
                free(yylval.sval);
            }
        }
        if (fp)
            fclose(fp);
        sbuf_free();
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
    symtab_clear();
    sbuf_free();
    if (fp)
        fclose(fp);
    return failed ? 1 : 0;
}
