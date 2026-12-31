/*
 * js.l - Portable POSIX lex scanner for ECMAScript 5.1 (yylex_raw)
 *
 * Wrapped by js_shim.c (which implements ECMA-262 5.1 ASI and lexical goal
 * switching between InputElementDiv and InputElementRegExp).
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

#define yylex yylex_raw

int lex_lineno = 1;
int lex_col = 1;
const char *lex_filename = "<stdin>";
int lex_errors = 0;

typedef enum { GOAL_DIV, GOAL_REGEXP } LexGoal;
extern LexGoal g_goal;
extern int g_saw_line_terminator;

extern int yyparse(void);
extern AstNode *parse_result;
extern int parse_errors;

/* Track active start condition so yywrap() catches EOF errors cleanly. */
enum JsLexState {
    JSTATE_INIT = 0,
    JSTATE_STR_SQ,
    JSTATE_STR_DQ,
    JSTATE_LINE_COMMENT,
    JSTATE_BLOCK_COMMENT
};
static int js_lex_state = JSTATE_INIT;
static int js_state_start_line = 1;

static void lex_error(const char *msg) {
    lex_errors++;
    fprintf(stderr, "%s:%d:%d: error: %s\n",
            lex_filename, lex_lineno, lex_col, msg);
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

static void sbuf_push_str(const char *s) {
    for (; *s; s++)
        sbuf_push(*s);
}

static void sbuf_push_utf8(unsigned int cp) {
    if (cp == 0) {
        /* Represent NUL safely as \0 escape text in C strings */
        sbuf_push('\\');
        sbuf_push('0');
    } else if (cp < 0x80u) {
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

static char *sbuf_dup(void) {
    char *copy = strdup(sbuf ? sbuf : "");
    if (!copy) {
        fprintf(stderr, "Out of memory\n");
        exit(1);
    }
    return copy;
}

static void sbuf_free(void) {
    free(sbuf);
    sbuf = NULL;
    sbuf_len = 0;
    sbuf_cap = 0;
}

/* Forward declarations for section-3 scanners */
static int scan_regexp(void);
static int parse_hex(const char *s, int len);
static int decode_identifier(const char *raw);
%}

%x STRING_SQ STRING_DQ LINE_COMMENT BLOCK_COMMENT

DIGIT       [0-9]
HEXDIG      [0-9A-Fa-f]
ID_START    ([A-Za-z_$\x80-\xFF]|\\u{HEXDIG}{4})
ID_PART     ([A-Za-z0-9_$\x80-\xFF]|\\u{HEXDIG}{4})
IDENT       {ID_START}{ID_PART}*
EXPONENT    [eE][+-]?{DIGIT}+

%%

 /* ========== Whitespace & Line Terminators (ES5.1 7.2-7.3) ========== */
[ \t\f\v]+          { lex_col += yyleng; }
\xC2\xA0            { lex_col += 1; /* U+00A0 NBSP */ }
\xEF\xBB\xBF        { /* U+FEFF BOM */ }
\r\n|\r|\n|\xE2\x80\xA8|\xE2\x80\xA9 {
                        g_saw_line_terminator = 1;
                        lex_lineno++;
                        lex_col = 1;
                    }

 /* ========== Comments (ES5.1 7.4) ========== */
"//"                {
                        lex_col += 2;
                        js_lex_state = JSTATE_LINE_COMMENT;
                        BEGIN(LINE_COMMENT);
                    }
<LINE_COMMENT>\r\n|\r|\n|\xE2\x80\xA8|\xE2\x80\xA9 {
                        g_saw_line_terminator = 1;
                        lex_lineno++;
                        lex_col = 1;
                        js_lex_state = JSTATE_INIT;
                        BEGIN(INITIAL);
                    }
<LINE_COMMENT>.     { lex_col++; }

"/*"                {
                        lex_col += 2;
                        js_lex_state = JSTATE_BLOCK_COMMENT;
                        js_state_start_line = lex_lineno;
                        BEGIN(BLOCK_COMMENT);
                    }
<BLOCK_COMMENT>"*/" {
                        lex_col += 2;
                        js_lex_state = JSTATE_INIT;
                        BEGIN(INITIAL);
                    }
<BLOCK_COMMENT>\r\n|\r|\n|\xE2\x80\xA8|\xE2\x80\xA9 {
                        g_saw_line_terminator = 1;
                        lex_lineno++;
                        lex_col = 1;
                    }
<BLOCK_COMMENT>.    { lex_col++; }

 /* ========== Identifiers & Keywords (ES5.1 7.6) ========== */
 /* Matched uniformly so `if\u0031` is an identifier and `\u0069f` errors. */
{IDENT}             {
                        lex_col += yyleng;
                        return decode_identifier(yytext);
                    }

 /* ========== Numeric Literals (ES5.1 7.8.3) ========== */
0[xX]{HEXDIG}+      {
                        lex_col += yyleng;
                        yylval.dval = (double)strtoull(yytext + 2, NULL, 16);
                        return TOK_NUM;
                    }
0[0-7]+             {
                        lex_col += yyleng;
                        yylval.dval = (double)strtoull(yytext, NULL, 8);
                        return TOK_NUM;
                    }
0[0-7]*[89]{DIGIT}* {
                        lex_error("invalid octal numeric literal");
                        lex_col += yyleng;
                        return TOK_LEX_ERROR;
                    }
(0|[1-9]{DIGIT}*)\.{DIGIT}*{EXPONENT}? {
                        lex_col += yyleng;
                        yylval.dval = strtod(yytext, NULL);
                        return TOK_NUM;
                    }
\.{DIGIT}+{EXPONENT}? {
                        lex_col += yyleng;
                        yylval.dval = strtod(yytext, NULL);
                        return TOK_NUM;
                    }
(0|[1-9]{DIGIT}*){EXPONENT} {
                        lex_col += yyleng;
                        yylval.dval = strtod(yytext, NULL);
                        return TOK_NUM;
                    }
(0|[1-9]{DIGIT}*)   {
                        lex_col += yyleng;
                        yylval.dval = strtod(yytext, NULL);
                        return TOK_NUM;
                    }
 /* Reject identifier start immediately after number (ES5.1 7.8.3) */
{DIGIT}+[A-Za-z_$][A-Za-z0-9_$]* {
                        lex_error("identifier immediately follows numeric literal");
                        lex_col += yyleng;
                        return TOK_LEX_ERROR;
                    }
0[0-9]+\.{DIGIT}*   {
                        lex_error("invalid leading zero in decimal literal");
                        lex_col += yyleng;
                        return TOK_LEX_ERROR;
                    }

 /* ========== String Literals (ES5.1 7.8.4) ========== */
\'                  {
                        lex_col++;
                        sbuf_reset();
                        js_lex_state = JSTATE_STR_SQ;
                        js_state_start_line = lex_lineno;
                        BEGIN(STRING_SQ);
                    }
<STRING_SQ>\'       {
                        lex_col++;
                        js_lex_state = JSTATE_INIT;
                        BEGIN(INITIAL);
                        yylval.sval = sbuf_dup();
                        return TOK_STR;
                    }
<STRING_SQ>\r\n|\r|\n|\xE2\x80\xA8|\xE2\x80\xA9 {
                        lex_error("unterminated string literal");
                        lex_lineno++;
                        lex_col = 1;
                        js_lex_state = JSTATE_INIT;
                        BEGIN(INITIAL);
                        return TOK_LEX_ERROR;
                    }
<STRING_SQ>\\n      { lex_col += 2; sbuf_push('\n'); }
<STRING_SQ>\\r      { lex_col += 2; sbuf_push('\r'); }
<STRING_SQ>\\t      { lex_col += 2; sbuf_push('\t'); }
<STRING_SQ>\\b      { lex_col += 2; sbuf_push('\b'); }
<STRING_SQ>\\f      { lex_col += 2; sbuf_push('\f'); }
<STRING_SQ>\\v      { lex_col += 2; sbuf_push('\v'); }
<STRING_SQ>\\0      { lex_col += 2; sbuf_push_utf8(0); }
<STRING_SQ>\\\'     { lex_col += 2; sbuf_push('\''); }
<STRING_SQ>\\\"     { lex_col += 2; sbuf_push('"'); }
<STRING_SQ>\\\\     { lex_col += 2; sbuf_push('\\'); }
<STRING_SQ>\\x{HEXDIG}{2} {
                        lex_col += 4;
                        sbuf_push_utf8((unsigned int)parse_hex(yytext + 2, 2));
                    }
<STRING_SQ>\\[0-7]{1,3} {
                        lex_col += yyleng;
                        sbuf_push_utf8(
                            (unsigned int)strtoul(yytext + 1, NULL, 8));
                    }
<STRING_SQ>\\u{HEXDIG}{4} {
                        lex_col += 6;
                        sbuf_push_utf8((unsigned int)parse_hex(yytext + 2, 4));
                    }
<STRING_SQ>\\(\r\n|\r|\n|\xE2\x80\xA8|\xE2\x80\xA9) {
                        lex_lineno++;
                        lex_col = 1;
                    }
<STRING_SQ>\\.      { lex_col += 2; sbuf_push(yytext[1]); }
<STRING_SQ>[^\'\\\r\n]+ {
                        lex_col += yyleng;
                        sbuf_push_str(yytext);
                    }

\"                  {
                        lex_col++;
                        sbuf_reset();
                        js_lex_state = JSTATE_STR_DQ;
                        js_state_start_line = lex_lineno;
                        BEGIN(STRING_DQ);
                    }
<STRING_DQ>\"       {
                        lex_col++;
                        js_lex_state = JSTATE_INIT;
                        BEGIN(INITIAL);
                        yylval.sval = sbuf_dup();
                        return TOK_STR;
                    }
<STRING_DQ>\r\n|\r|\n|\xE2\x80\xA8|\xE2\x80\xA9 {
                        lex_error("unterminated string literal");
                        lex_lineno++;
                        lex_col = 1;
                        js_lex_state = JSTATE_INIT;
                        BEGIN(INITIAL);
                        return TOK_LEX_ERROR;
                    }
<STRING_DQ>\\n      { lex_col += 2; sbuf_push('\n'); }
<STRING_DQ>\\r      { lex_col += 2; sbuf_push('\r'); }
<STRING_DQ>\\t      { lex_col += 2; sbuf_push('\t'); }
<STRING_DQ>\\b      { lex_col += 2; sbuf_push('\b'); }
<STRING_DQ>\\f      { lex_col += 2; sbuf_push('\f'); }
<STRING_DQ>\\v      { lex_col += 2; sbuf_push('\v'); }
<STRING_DQ>\\0      { lex_col += 2; sbuf_push_utf8(0); }
<STRING_DQ>\\\'     { lex_col += 2; sbuf_push('\''); }
<STRING_DQ>\\\"     { lex_col += 2; sbuf_push('"'); }
<STRING_DQ>\\\\     { lex_col += 2; sbuf_push('\\'); }
<STRING_DQ>\\x{HEXDIG}{2} {
                        lex_col += 4;
                        sbuf_push_utf8((unsigned int)parse_hex(yytext + 2, 2));
                    }
<STRING_DQ>\\[0-7]{1,3} {
                        lex_col += yyleng;
                        sbuf_push_utf8(
                            (unsigned int)strtoul(yytext + 1, NULL, 8));
                    }
<STRING_DQ>\\u{HEXDIG}{4} {
                        lex_col += 6;
                        sbuf_push_utf8((unsigned int)parse_hex(yytext + 2, 4));
                    }
<STRING_DQ>\\(\r\n|\r|\n|\xE2\x80\xA8|\xE2\x80\xA9) {
                        lex_lineno++;
                        lex_col = 1;
                    }
<STRING_DQ>\\.      { lex_col += 2; sbuf_push(yytext[1]); }
<STRING_DQ>[^\"\\\r\n]+ {
                        lex_col += yyleng;
                        sbuf_push_str(yytext);
                    }

 /* ========== Multi-character Punctuators (ES5.1 7.7) ========== */
">>>="              { lex_col += 4; return TOK_USHR_ASSIGN; }
">>>"               { lex_col += 3; return TOK_USHR; }
">>="               { lex_col += 3; return TOK_SHR_ASSIGN; }
">>"                { lex_col += 2; return TOK_SHR; }
"<<="               { lex_col += 3; return TOK_SHL_ASSIGN; }
"<<"                { lex_col += 2; return TOK_SHL; }
"<="                { lex_col += 2; return TOK_LE; }
">="                { lex_col += 2; return TOK_GE; }
"==="               { lex_col += 3; return TOK_EQEQEQ; }
"!=="               { lex_col += 3; return TOK_NEQEQ; }
"=="                { lex_col += 2; return TOK_EQEQ; }
"!="                { lex_col += 2; return TOK_NEQ; }
"&&"                { lex_col += 2; return TOK_ANDAND; }
"||"                { lex_col += 2; return TOK_OROR; }
"++"                { lex_col += 2; return TOK_INC; }
"--"                { lex_col += 2; return TOK_DEC; }
"+="                { lex_col += 2; return TOK_ADD_ASSIGN; }
"-="                { lex_col += 2; return TOK_SUB_ASSIGN; }
"*="                { lex_col += 2; return TOK_MUL_ASSIGN; }
"/="                {
                        if (g_goal == GOAL_REGEXP) {
                            lex_col += 1;
                            unput('=');
                            return scan_regexp();
                        }
                        lex_col += 2;
                        return TOK_DIV_ASSIGN;
                    }
"%="                { lex_col += 2; return TOK_MOD_ASSIGN; }
"&="                { lex_col += 2; return TOK_AND_ASSIGN; }
"|="                { lex_col += 2; return TOK_OR_ASSIGN; }
"^="                { lex_col += 2; return TOK_XOR_ASSIGN; }

"/"                 {
                        lex_col++;
                        if (g_goal == GOAL_REGEXP)
                            return scan_regexp();
                        return '/';
                    }

[{}()\[\];,.:?+\-*%<>=!~&|^] {
                        lex_col++;
                        return (unsigned char)yytext[0];
                    }

.                   {
                        lex_error("unexpected character");
                        lex_col++;
                        return TOK_LEX_ERROR;
                    }

%%

int yywrap(void) {
    if (js_lex_state == JSTATE_BLOCK_COMMENT) {
        lex_errors++;
        fprintf(stderr, "%s:%d:1: error: unterminated block comment at EOF\n",
                lex_filename, js_state_start_line);
    } else if (js_lex_state == JSTATE_STR_SQ ||
               js_lex_state == JSTATE_STR_DQ) {
        lex_errors++;
        fprintf(stderr, "%s:%d:1: error: unterminated string literal at EOF\n",
                lex_filename, js_state_start_line);
    }
    return 1;
}

static int parse_hex(const char *s, int len) {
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

static int lookup_keyword(const char *s) {
    static const struct { const char *word; int tok; } kws[] = {
        {"break", TOK_BREAK}, {"case", TOK_CASE}, {"catch", TOK_CATCH},
        {"class", TOK_CLASS}, {"const", TOK_CONST}, {"continue", TOK_CONTINUE},
        {"debugger", TOK_DEBUGGER}, {"default", TOK_DEFAULT},
        {"delete", TOK_DELETE}, {"do", TOK_DO}, {"else", TOK_ELSE},
        {"enum", TOK_ENUM}, {"export", TOK_EXPORT}, {"extends", TOK_EXTENDS},
        {"false", TOK_FALSE}, {"finally", TOK_FINALLY}, {"for", TOK_FOR},
        {"function", TOK_FUNCTION}, {"if", TOK_IF}, {"import", TOK_IMPORT},
        {"in", TOK_IN}, {"instanceof", TOK_INSTANCEOF}, {"new", TOK_NEW},
        {"null", TOK_NULL}, {"return", TOK_RETURN}, {"super", TOK_SUPER},
        {"switch", TOK_SWITCH}, {"this", TOK_THIS}, {"throw", TOK_THROW},
        {"true", TOK_TRUE}, {"try", TOK_TRY}, {"typeof", TOK_TYPEOF},
        {"var", TOK_VAR}, {"void", TOK_VOID}, {"while", TOK_WHILE},
        {"with", TOK_WITH}, {NULL, 0}
    };
    for (int i = 0; kws[i].word; i++) {
        if (strcmp(s, kws[i].word) == 0)
            return kws[i].tok;
    }
    return 0;
}

static bool is_ident_start_cp(unsigned int cp) {
    return (cp >= 'a' && cp <= 'z') || (cp >= 'A' && cp <= 'Z') ||
           cp == '_' || cp == '$' || cp >= 0x80u;
}

static bool is_ident_part_cp(unsigned int cp) {
    return is_ident_start_cp(cp) || (cp >= '0' && cp <= '9');
}

/*
 * Decode \uXXXX escapes in an identifier and enforce ES5.1 7.6:
 * - Escaped code points must satisfy IdentifierStart / IdentifierPart
 * - An identifier containing escapes cannot decode to a ReservedWord.
 */
static int decode_identifier(const char *raw) {
    bool has_escape = (strchr(raw, '\\') != NULL);
    if (!has_escape) {
        int kw = lookup_keyword(raw);
        if (kw != 0) {
            if (kw == TOK_TRUE) yylval.ival = 1;
            else if (kw == TOK_FALSE) yylval.ival = 0;
            return kw;
        }
        yylval.sval = strdup(raw);
        return TOK_IDENT;
    }

    sbuf_reset();
    bool first = true;
    for (size_t i = 0; raw[i]; ) {
        if (raw[i] == '\\' && raw[i + 1] == 'u') {
            unsigned int cp = (unsigned int)parse_hex(raw + i + 2, 4);
            if (first ? !is_ident_start_cp(cp) : !is_ident_part_cp(cp)) {
                lex_error("invalid Unicode escape in identifier");
                return TOK_LEX_ERROR;
            }
            sbuf_push_utf8(cp);
            i += 6;
        } else {
            sbuf_push(raw[i]);
            i++;
        }
        first = false;
    }

    if (lookup_keyword(sbuf) != 0) {
        lex_error("keyword cannot contain Unicode escape sequences");
        return TOK_LEX_ERROR;
    }
    yylval.sval = sbuf_dup();
    return TOK_IDENT;
}

/* Hand-coded RegularExpressionLiteral scanner (ES5.1 7.8.5). */
static int scan_regexp(void) {
    int c;
    bool in_class = false;
    bool closed = false;

    sbuf_reset();
    while ((c = input()) != EOF && c != 0) {
        lex_col++;
        if (c == '\\') {
            sbuf_push('\\');
            c = input();
            if (c == EOF || c == 0 || c == '\n' || c == '\r') {
                lex_error("unterminated regular expression literal");
                return TOK_LEX_ERROR;
            }
            lex_col++;
            sbuf_push((char)c);
        } else if (c == '[') {
            in_class = true;
            sbuf_push('[');
        } else if (c == ']' && in_class) {
            in_class = false;
            sbuf_push(']');
        } else if (c == '/' && !in_class) {
            closed = true;
            break;
        } else if (c == '\n' || c == '\r') {
            lex_error("unterminated regular expression literal");
            return TOK_LEX_ERROR;
        } else {
            sbuf_push((char)c);
        }
    }

    if (!closed) {
        lex_error("unterminated regular expression literal at EOF");
        return TOK_LEX_ERROR;
    }
    char *pattern = sbuf_dup();

    /* Scan flags: ES5.1 permits g, i, m with no duplicates. */
    sbuf_reset();
    bool has_g = false, has_i = false, has_m = false;
    while ((c = input()) != EOF && c != 0) {
        if (c == 'g' || c == 'i' || c == 'm') {
            lex_col++;
            if ((c == 'g' && has_g) || (c == 'i' && has_i) ||
                (c == 'm' && has_m)) {
                free(pattern);
                lex_error("duplicate regular expression flag");
                return TOK_LEX_ERROR;
            }
            if (c == 'g') has_g = true;
            if (c == 'i') has_i = true;
            if (c == 'm') has_m = true;
            sbuf_push((char)c);
        } else if (isalnum(c) || c == '_' || c == '$') {
            free(pattern);
            lex_error("invalid regular expression flag");
            return TOK_LEX_ERROR;
        } else {
            unput(c);
            break;
        }
    }

    yylval.regexp.pattern = pattern;
    yylval.regexp.flags = sbuf_dup();
    return TOK_REGEXP;
}

#undef yylex
extern int yylex(void);

static const char *token_name(int tok) {
    switch (tok) {
    case TOK_NUM:       return "NUM";
    case TOK_STR:       return "STR";
    case TOK_IDENT:     return "IDENT";
    case TOK_REGEXP:    return "REGEXP";
    case TOK_TRUE:      return "TRUE";
    case TOK_FALSE:     return "FALSE";
    case TOK_NULL:      return "NULL";
    case TOK_THIS:      return "THIS";
    case TOK_LEX_ERROR: return "LEX_ERROR";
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
            if (tok == TOK_IDENT || tok == TOK_STR) {
                free(yylval.sval);
            } else if (tok == TOK_REGEXP) {
                free(yylval.regexp.pattern);
                free(yylval.regexp.flags);
            }
        }
        sbuf_free();
        if (fp)
            fclose(fp);
        return lex_errors ? 1 : 0;
    }

    int result = yyparse();
    int failed = (result != 0 || lex_errors > 0 || parse_errors > 0);
    if (!failed && parse_result != NULL) {
        if (dump_ast)
            ast_print(parse_result, 0);
        if (dump_dot)
            ast_print_dot(parse_result, stdout);
    }

    ast_free(parse_result);
    sbuf_free();
    if (fp)
        fclose(fp);
    return failed ? 1 : 0;
}
