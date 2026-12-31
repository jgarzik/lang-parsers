/*
 * sql.l - Portable POSIX lex lexer for SQL:1999 (ISO/IEC 9075:1999)
 *
 * Features:
 * - Case-insensitive keyword lookup via binary search over a sorted table.
 * - Dynamic growable buffer for string literals and delimited identifiers.
 * - Nested block comments per ISO/IEC 9075-2:1999 section 5.2.
 * - Portable EOF error detection via yywrap() (no flex-only <<EOF>>).
 * - Thin 1-token lookahead yylex() wrapper (PostgreSQL base_yylex pattern)
 *   that merges WITH + ORDINALITY and WITH + TIME into single lookahead
 *   tokens so the LALR(1) grammar has zero shift/reduce conflicts.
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
#if defined(YYDEBUG) && YYDEBUG
extern int yydebug;
#endif

/* ========== Location & Error Tracking ========== */

int lex_lineno = 1;
int lex_col = 1;
const char *lex_filename = "<stdin>";
int lex_errors = 0;

static int tok_line = 1;
static int tok_col = 1;

static void lex_error_at(int line, int col, const char *msg) {
    lex_errors++;
    fprintf(stderr, "%s:%d:%d: error: %s\n",
            lex_filename, line, col, msg);
}

static void advance_col(void) {
    tok_line = lex_lineno;
    tok_col = lex_col;
    lex_col += (int)yyleng;
}

/* ========== Active Start Condition State (Portable EOF Checks) ========== */

enum SqlLexState {
    SSTATE_INIT = 0,
    SSTATE_STRING,
    SSTATE_DELIM,
    SSTATE_LINE_COMMENT,
    SSTATE_BLOCK_COMMENT
};

static int sql_lex_state = SSTATE_INIT;
static int state_start_line = 1;
static int state_start_col = 1;
static int comment_depth = 0;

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
    if (sbuf_len + 2 > sbuf_cap) {
        sbuf_cap *= 2;
        sbuf = (char *)realloc(sbuf, sbuf_cap);
        if (!sbuf) {
            fprintf(stderr, "Out of memory\n");
            exit(1);
        }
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

/* ========== Keyword Table (ASCII-Sorted for Binary Search) ========== */

typedef struct {
    const char *name;
    int token;
} Keyword;

static const Keyword keywords[] = {
    {"ABS", KW_ABS},
    {"ABSOLUTE", KW_ABSOLUTE},
    {"ACTION", KW_ACTION},
    {"ADD", KW_ADD},
    {"ADMIN", KW_ADMIN},
    {"AFTER", KW_AFTER},
    {"ALL", KW_ALL},
    {"ALLOCATE", KW_ALLOCATE},
    {"ALTER", KW_ALTER},
    {"AND", KW_AND},
    {"ANY", KW_ANY},
    {"ARE", KW_ARE},
    {"ARRAY", KW_ARRAY},
    {"AS", KW_AS},
    {"ASC", KW_ASC},
    {"ASENSITIVE", KW_ASENSITIVE},
    {"ASSERTION", KW_ASSERTION},
    {"ASSIGNMENT", KW_ASSIGNMENT},
    {"ASYMMETRIC", KW_ASYMMETRIC},
    {"AT", KW_AT},
    {"ATOMIC", KW_ATOMIC},
    {"ATTRIBUTE", KW_ATTRIBUTE},
    {"AUTHORIZATION", KW_AUTHORIZATION},
    {"AVG", KW_AVG},
    {"BEFORE", KW_BEFORE},
    {"BEGIN", KW_BEGIN},
    {"BETWEEN", KW_BETWEEN},
    {"BIGINT", KW_BIGINT},
    {"BIT", KW_BIT},
    {"BIT_LENGTH", KW_BIT_LENGTH},
    {"BLOB", KW_BLOB},
    {"BOOLEAN", KW_BOOLEAN},
    {"BOTH", KW_BOTH},
    {"BREADTH", KW_BREADTH},
    {"BY", KW_BY},
    {"CALL", KW_CALL},
    {"CARDINALITY", KW_CARDINALITY},
    {"CASCADE", KW_CASCADE},
    {"CASCADED", KW_CASCADED},
    {"CASE", KW_CASE},
    {"CAST", KW_CAST},
    {"CATALOG", KW_CATALOG},
    {"CHAIN", KW_CHAIN},
    {"CHAR", KW_CHAR},
    {"CHARACTER", KW_CHARACTER},
    {"CHARACTER_LENGTH", KW_CHAR_LENGTH},
    {"CHAR_LENGTH", KW_CHAR_LENGTH},
    {"CHECK", KW_CHECK},
    {"CLOB", KW_CLOB},
    {"CLOSE", KW_CLOSE},
    {"COALESCE", KW_COALESCE},
    {"COLLATE", KW_COLLATE},
    {"COLLATION", KW_COLLATION},
    {"COLUMN", KW_COLUMN},
    {"COMMIT", KW_COMMIT},
    {"COMMITTED", KW_COMMITTED},
    {"CONNECT", KW_CONNECT},
    {"CONNECTION", KW_CONNECTION},
    {"CONSTRAINT", KW_CONSTRAINT},
    {"CONSTRAINTS", KW_CONSTRAINTS},
    {"CONTAINS", KW_CONTAINS},
    {"CONTINUE", KW_CONTINUE},
    {"CONVERT", KW_CONVERT},
    {"CORRESPONDING", KW_CORRESPONDING},
    {"COUNT", KW_COUNT},
    {"CREATE", KW_CREATE},
    {"CROSS", KW_CROSS},
    {"CUBE", KW_CUBE},
    {"CUME_DIST", KW_CUME_DIST},
    {"CURRENT", KW_CURRENT},
    {"CURRENT_DATE", KW_CURRENT_DATE},
    {"CURRENT_PATH", KW_CURRENT_PATH},
    {"CURRENT_ROLE", KW_CURRENT_ROLE},
    {"CURRENT_TIME", KW_CURRENT_TIME},
    {"CURRENT_TIMESTAMP", KW_CURRENT_TIMESTAMP},
    {"CURRENT_USER", KW_CURRENT_USER},
    {"CURSOR", KW_CURSOR},
    {"CYCLE", KW_CYCLE},
    {"DATA", KW_DATA},
    {"DATE", KW_DATE},
    {"DAY", KW_DAY},
    {"DEALLOCATE", KW_DEALLOCATE},
    {"DEC", KW_DEC},
    {"DECIMAL", KW_DECIMAL},
    {"DECLARE", KW_DECLARE},
    {"DEFAULT", KW_DEFAULT},
    {"DEFERRABLE", KW_DEFERRABLE},
    {"DEFERRED", KW_DEFERRED},
    {"DEFINER", KW_DEFINER},
    {"DELETE", KW_DELETE},
    {"DENSE_RANK", KW_DENSE_RANK},
    {"DEPTH", KW_DEPTH},
    {"DEREF", KW_DEREF},
    {"DESC", KW_DESC},
    {"DESCRIBE", KW_DESCRIBE},
    {"DESCRIPTOR", KW_DESCRIPTOR},
    {"DETERMINISTIC", KW_DETERMINISTIC},
    {"DIAGNOSTICS", KW_DIAGNOSTICS},
    {"DISCONNECT", KW_DISCONNECT},
    {"DISTINCT", KW_DISTINCT},
    {"DO", KW_DO},
    {"DOMAIN", KW_DOMAIN},
    {"DOUBLE", KW_DOUBLE},
    {"DROP", KW_DROP},
    {"EACH", KW_EACH},
    {"ELSE", KW_ELSE},
    {"ELSEIF", KW_ELSEIF},
    {"END", KW_END},
    {"EQUALS", KW_EQUALS},
    {"ESCAPE", KW_ESCAPE},
    {"EVERY", KW_EVERY},
    {"EXCEPT", KW_EXCEPT},
    {"EXCEPTION", KW_EXCEPTION},
    {"EXCLUDE", KW_EXCLUDE},
    {"EXECUTE", KW_EXECUTE},
    {"EXISTS", KW_EXISTS},
    {"EXIT", KW_EXIT},
    {"EXTRACT", KW_EXTRACT},
    {"FALSE", KW_FALSE},
    {"FETCH", KW_FETCH},
    {"FILTER", KW_FILTER},
    {"FINAL", KW_FINAL},
    {"FIRST", KW_FIRST},
    {"FIRST_VALUE", KW_FIRST_VALUE},
    {"FLOAT", KW_FLOAT},
    {"FOLLOWING", KW_FOLLOWING},
    {"FOR", KW_FOR},
    {"FOREIGN", KW_FOREIGN},
    {"FOUND", KW_FOUND},
    {"FREE", KW_FREE},
    {"FROM", KW_FROM},
    {"FULL", KW_FULL},
    {"FUNCTION", KW_FUNCTION},
    {"GET", KW_GET},
    {"GLOBAL", KW_GLOBAL},
    {"GRANT", KW_GRANT},
    {"GROUP", KW_GROUP},
    {"GROUPING", KW_GROUPING},
    {"GROUPS", KW_GROUPS},
    {"HANDLER", KW_HANDLER},
    {"HAVING", KW_HAVING},
    {"HOLD", KW_HOLD},
    {"HOUR", KW_HOUR},
    {"IF", KW_IF},
    {"IMMEDIATE", KW_IMMEDIATE},
    {"IN", KW_IN},
    {"INDEX", KW_INDEX},
    {"INITIALLY", KW_INITIALLY},
    {"INNER", KW_INNER},
    {"INOUT", KW_INOUT},
    {"INPUT", KW_INPUT},
    {"INSENSITIVE", KW_INSENSITIVE},
    {"INSERT", KW_INSERT},
    {"INSTANTIABLE", KW_INSTANTIABLE},
    {"INSTEAD", KW_INSTEAD},
    {"INT", KW_INT},
    {"INTEGER", KW_INTEGER},
    {"INTERSECT", KW_INTERSECT},
    {"INTERVAL", KW_INTERVAL},
    {"INTO", KW_INTO},
    {"INVOKER", KW_INVOKER},
    {"IS", KW_IS},
    {"ISOLATION", KW_ISOLATION},
    {"ITERATE", KW_ITERATE},
    {"JOIN", KW_JOIN},
    {"KEY", KW_KEY},
    {"LAG", KW_LAG},
    {"LANGUAGE", KW_LANGUAGE},
    {"LAST", KW_LAST},
    {"LAST_VALUE", KW_LAST_VALUE},
    {"LATERAL", KW_LATERAL},
    {"LEAD", KW_LEAD},
    {"LEADING", KW_LEADING},
    {"LEAVE", KW_LEAVE},
    {"LEFT", KW_LEFT},
    {"LEVEL", KW_LEVEL},
    {"LIKE", KW_LIKE},
    {"LOCAL", KW_LOCAL},
    {"LOCALTIME", KW_LOCALTIME},
    {"LOCALTIMESTAMP", KW_LOCALTIMESTAMP},
    {"LOCATOR", KW_LOCATOR},
    {"LOOP", KW_LOOP},
    {"LOWER", KW_LOWER},
    {"MAP", KW_MAP},
    {"MATCH", KW_MATCH},
    {"MAX", KW_MAX},
    {"MIN", KW_MIN},
    {"MINUTE", KW_MINUTE},
    {"MOD", KW_MOD},
    {"MODIFIES", KW_MODIFIES},
    {"MODULE", KW_MODULE},
    {"MONTH", KW_MONTH},
    {"NAMES", KW_NAMES},
    {"NATIONAL", KW_NATIONAL},
    {"NATURAL", KW_NATURAL},
    {"NCHAR", KW_NCHAR},
    {"NCLOB", KW_NCLOB},
    {"NEW", KW_NEW},
    {"NEXT", KW_NEXT},
    {"NO", KW_NO},
    {"NONE", KW_NONE},
    {"NOT", KW_NOT},
    {"NTH_VALUE", KW_NTH_VALUE},
    {"NTILE", KW_NTILE},
    {"NULL", KW_NULL},
    {"NULLIF", KW_NULLIF},
    {"NULLS", KW_NULLS},
    {"NUMERIC", KW_NUMERIC},
    {"NVARCHAR", KW_NVARCHAR},
    {"OCTET_LENGTH", KW_OCTET_LENGTH},
    {"OF", KW_OF},
    {"OLD", KW_OLD},
    {"ON", KW_ON},
    {"ONLY", KW_ONLY},
    {"OPEN", KW_OPEN},
    {"OPTION", KW_OPTION},
    {"OR", KW_OR},
    {"ORDER", KW_ORDER},
    {"ORDERING", KW_ORDERING},
    {"ORDINALITY", KW_ORDINALITY},
    {"OTHERS", KW_OTHERS},
    {"OUT", KW_OUT},
    {"OUTER", KW_OUTER},
    {"OUTPUT", KW_OUTPUT},
    {"OVER", KW_OVER},
    {"OVERLAPS", KW_OVERLAPS},
    {"OVERLAY", KW_OVERLAY},
    {"PAD", KW_PAD},
    {"PARTIAL", KW_PARTIAL},
    {"PARTITION", KW_PARTITION},
    {"PATH", KW_PATH},
    {"PERCENT_RANK", KW_PERCENT_RANK},
    {"PLACING", KW_PLACING},
    {"POSITION", KW_POSITION},
    {"PRECEDING", KW_PRECEDING},
    {"PRECISION", KW_PRECISION},
    {"PREPARE", KW_PREPARE},
    {"PRESERVE", KW_PRESERVE},
    {"PRIMARY", KW_PRIMARY},
    {"PRIOR", KW_PRIOR},
    {"PRIVILEGES", KW_PRIVILEGES},
    {"PROCEDURE", KW_PROCEDURE},
    {"PUBLIC", KW_PUBLIC},
    {"RANGE", KW_RANGE},
    {"RANK", KW_RANK},
    {"READ", KW_READ},
    {"READS", KW_READS},
    {"REAL", KW_REAL},
    {"RECURSIVE", KW_RECURSIVE},
    {"REF", KW_REF},
    {"REFERENCES", KW_REFERENCES},
    {"REFERENCING", KW_REFERENCING},
    {"RELATIVE", KW_RELATIVE},
    {"RELEASE", KW_RELEASE},
    {"RENAME", KW_RENAME},
    {"REPEAT", KW_REPEAT},
    {"REPEATABLE", KW_REPEATABLE},
    {"RESIGNAL", KW_RESIGNAL},
    {"RESTRICT", KW_RESTRICT},
    {"RETURN", KW_RETURN},
    {"RETURNS", KW_RETURNS},
    {"REVOKE", KW_REVOKE},
    {"RIGHT", KW_RIGHT},
    {"ROLE", KW_ROLE},
    {"ROLLBACK", KW_ROLLBACK},
    {"ROLLUP", KW_ROLLUP},
    {"ROUTINE", KW_ROUTINE},
    {"ROW", KW_ROW},
    {"ROWS", KW_ROWS},
    {"ROW_NUMBER", KW_ROW_NUMBER},
    {"SAVEPOINT", KW_SAVEPOINT},
    {"SCHEMA", KW_SCHEMA},
    {"SCOPE", KW_SCOPE},
    {"SCROLL", KW_SCROLL},
    {"SEARCH", KW_SEARCH},
    {"SECOND", KW_SECOND},
    {"SECURITY", KW_SECURITY},
    {"SELECT", KW_SELECT},
    {"SENSITIVE", KW_SENSITIVE},
    {"SERIALIZABLE", KW_SERIALIZABLE},
    {"SESSION", KW_SESSION},
    {"SESSION_USER", KW_SESSION_USER},
    {"SET", KW_SET},
    {"SETS", KW_SETS},
    {"SIGNAL", KW_SIGNAL},
    {"SIMILAR", KW_SIMILAR},
    {"SIMPLE", KW_SIMPLE},
    {"SIZE", KW_SIZE},
    {"SMALLINT", KW_SMALLINT},
    {"SOME", KW_SOME},
    {"SPACE", KW_SPACE},
    {"SPECIFIC", KW_SPECIFIC},
    {"SPECIFICTYPE", KW_SPECIFICTYPE},
    {"SQL", KW_SQL},
    {"SQLEXCEPTION", KW_SQLEXCEPTION},
    {"SQLSTATE", KW_SQLSTATE},
    {"SQLWARNING", KW_SQLWARNING},
    {"START", KW_START},
    {"STATE", KW_STATE},
    {"STATEMENT", KW_STATEMENT},
    {"SUBSTRING", KW_SUBSTRING},
    {"SUM", KW_SUM},
    {"SYMMETRIC", KW_SYMMETRIC},
    {"SYSTEM_USER", KW_SYSTEM_USER},
    {"TABLE", KW_TABLE},
    {"TEMPORARY", KW_TEMPORARY},
    {"THEN", KW_THEN},
    {"TIES", KW_TIES},
    {"TIME", KW_TIME},
    {"TIMESTAMP", KW_TIMESTAMP},
    {"TIMEZONE_HOUR", KW_TIMEZONE_HOUR},
    {"TIMEZONE_MINUTE", KW_TIMEZONE_MINUTE},
    {"TO", KW_TO},
    {"TRAILING", KW_TRAILING},
    {"TRANSACTION", KW_TRANSACTION},
    {"TRANSFORM", KW_TRANSFORM},
    {"TRANSFORMS", KW_TRANSFORMS},
    {"TRANSLATE", KW_TRANSLATE},
    {"TRANSLATION", KW_TRANSLATION},
    {"TREAT", KW_TREAT},
    {"TRIGGER", KW_TRIGGER},
    {"TRIM", KW_TRIM},
    {"TRUE", KW_TRUE},
    {"TYPE", KW_TYPE},
    {"UNBOUNDED", KW_UNBOUNDED},
    {"UNCOMMITTED", KW_UNCOMMITTED},
    {"UNDER", KW_UNDER},
    {"UNDO", KW_UNDO},
    {"UNION", KW_UNION},
    {"UNIQUE", KW_UNIQUE},
    {"UNKNOWN", KW_UNKNOWN},
    {"UNNEST", KW_UNNEST},
    {"UNTIL", KW_UNTIL},
    {"UPDATE", KW_UPDATE},
    {"UPPER", KW_UPPER},
    {"USAGE", KW_USAGE},
    {"USER", KW_USER},
    {"USING", KW_USING},
    {"VALUE", KW_VALUE},
    {"VALUES", KW_VALUES},
    {"VARCHAR", KW_VARCHAR},
    {"VARYING", KW_VARYING},
    {"VIEW", KW_VIEW},
    {"WHEN", KW_WHEN},
    {"WHERE", KW_WHERE},
    {"WHILE", KW_WHILE},
    {"WINDOW", KW_WINDOW},
    {"WITH", KW_WITH},
    {"WITHOUT", KW_WITHOUT},
    {"WORK", KW_WORK},
    {"WRITE", KW_WRITE},
    {"YEAR", KW_YEAR},
    {"ZONE", KW_ZONE},
};

#define NUM_KEYWORDS (sizeof(keywords) / sizeof(keywords[0]))

static int keyword_lookup(const char *name) {
    int lo = 0;
    int hi = (int)NUM_KEYWORDS - 1;
    while (lo <= hi) {
        int mid = lo + (hi - lo) / 2;
        int cmp = strcmp(name, keywords[mid].name);
        if (cmp == 0) return keywords[mid].token;
        if (cmp < 0) hi = mid - 1;
        else lo = mid + 1;
    }
    return 0;
}

static int check_keyword_or_ident(const char *text) {
    char upper[256];
    int i;
    for (i = 0; text[i] && i < 255; i++) {
        upper[i] = (char)toupper((unsigned char)text[i]);
    }
    upper[i] = '\0';

    if (text[i] == '\0') {
        int token = keyword_lookup(upper);
        if (token != 0) return token;
    }

    yylval.sval = ast_strdup(text);
    return IDENTIFIER;
}
%}

%x STRING_LIT DELIM_IDENT SINGLE_COMMENT BLOCK_COMMENT

DIGIT       [0-9]
IDENT_START [A-Za-z_]
IDENT_CHAR  [A-Za-z0-9_]

%%

 /* ========== Whitespace and Newlines ========== */

[ \t\r\f]+              { lex_col += (int)yyleng; }
\n                      { lex_lineno++; lex_col = 1; }

 /* ========== Comments (ISO/IEC 9075-2:1999 section 5.2) ========== */

"--" {
    lex_col += 2;
    sql_lex_state = SSTATE_LINE_COMMENT;
    BEGIN(SINGLE_COMMENT);
}
<SINGLE_COMMENT>[^\n]*  { lex_col += (int)yyleng; }
<SINGLE_COMMENT>\n {
    lex_lineno++;
    lex_col = 1;
    sql_lex_state = SSTATE_INIT;
    BEGIN(INITIAL);
}

"/*" {
    state_start_line = lex_lineno;
    state_start_col = lex_col;
    lex_col += 2;
    comment_depth = 1;
    sql_lex_state = SSTATE_BLOCK_COMMENT;
    BEGIN(BLOCK_COMMENT);
}
<BLOCK_COMMENT>"/*" {
    lex_col += 2;
    comment_depth++;
}
<BLOCK_COMMENT>"*/" {
    lex_col += 2;
    if (--comment_depth == 0) {
        sql_lex_state = SSTATE_INIT;
        BEGIN(INITIAL);
    }
}
<BLOCK_COMMENT>\n       { lex_lineno++; lex_col = 1; }
<BLOCK_COMMENT>.        { lex_col++; }

 /* ========== Multi-character Operators ========== */

"<>"                    { advance_col(); return NE; }
"!="                    { advance_col(); return NE; }
"<="                    { advance_col(); return LE; }
">="                    { advance_col(); return GE; }
"||"                    { advance_col(); return CONCAT; }
"::"                    { advance_col(); return DOUBLE_COLON; }
"->"                    { advance_col(); return ARROW; }

 /* ========== Single-character Operators ========== */

"="                     { advance_col(); return '='; }
"<"                     { advance_col(); return '<'; }
">"                     { advance_col(); return '>'; }
"+"                     { advance_col(); return '+'; }
"-"                     { advance_col(); return '-'; }
"*"                     { advance_col(); return '*'; }
"/"                     { advance_col(); return '/'; }
"%"                     { advance_col(); return '%'; }
"("                     { advance_col(); return '('; }
")"                     { advance_col(); return ')'; }
"["                     { advance_col(); return '['; }
"]"                     { advance_col(); return ']'; }
","                     { advance_col(); return ','; }
";"                     { advance_col(); return ';'; }
"."                     { advance_col(); return '.'; }
":"                     { advance_col(); return ':'; }
"?"                     { advance_col(); return '?'; }

 /* ========== String Literals ========== */

[Nn]?\' {
    state_start_line = lex_lineno;
    state_start_col = lex_col;
    lex_col += (int)yyleng;
    sbuf_reset();
    sql_lex_state = SSTATE_STRING;
    BEGIN(STRING_LIT);
}
<STRING_LIT>\'\'        { sbuf_push('\''); lex_col += 2; }
<STRING_LIT>\' {
    lex_col++;
    tok_line = state_start_line;
    tok_col = state_start_col;
    yylval.sval = ast_strdup(sbuf);
    sql_lex_state = SSTATE_INIT;
    BEGIN(INITIAL);
    return STRING_LITERAL;
}
<STRING_LIT>\n          { sbuf_push('\n'); lex_lineno++; lex_col = 1; }
<STRING_LIT>.           { sbuf_push(yytext[0]); lex_col++; }

 /* ========== Delimited Identifiers (double-quoted) ========== */

\" {
    state_start_line = lex_lineno;
    state_start_col = lex_col;
    lex_col++;
    sbuf_reset();
    sql_lex_state = SSTATE_DELIM;
    BEGIN(DELIM_IDENT);
}
<DELIM_IDENT>\"\"       { sbuf_push('"'); lex_col += 2; }
<DELIM_IDENT>\" {
    lex_col++;
    tok_line = state_start_line;
    tok_col = state_start_col;
    sql_lex_state = SSTATE_INIT;
    BEGIN(INITIAL);
    if (sbuf_len == 0) {
        lex_error_at(tok_line, tok_col, "empty delimited identifier");
        return LEX_ERROR;
    }
    yylval.sval = ast_strdup(sbuf);
    return DELIMITED_IDENTIFIER;
}
<DELIM_IDENT>\n         { sbuf_push('\n'); lex_lineno++; lex_col = 1; }
<DELIM_IDENT>.          { sbuf_push(yytext[0]); lex_col++; }

 /* ========== Bit and Hex String Literals ========== */

[Bb]\'[01]*\' {
    advance_col();
    sbuf_reset();
    for (int i = 2; i < (int)yyleng - 1; i++) sbuf_push(yytext[i]);
    yylval.sval = ast_strdup(sbuf);
    return BIT_STRING_LITERAL;
}
[Bb]\'[^'\n]*\' {
    advance_col();
    lex_error_at(tok_line, tok_col, "invalid bit string literal");
    return LEX_ERROR;
}

[Xx]\'[0-9A-Fa-f]*\' {
    advance_col();
    sbuf_reset();
    for (int i = 2; i < (int)yyleng - 1; i++) sbuf_push(yytext[i]);
    yylval.sval = ast_strdup(sbuf);
    return HEX_STRING_LITERAL;
}
[Xx]\'[^'\n]*\' {
    advance_col();
    lex_error_at(tok_line, tok_col, "invalid hex string literal");
    return LEX_ERROR;
}

 /* ========== Numeric Literals ========== */

{DIGIT}+"."{DIGIT}*([Ee][+-]?{DIGIT}+)? {
    advance_col();
    yylval.dval = strtod(yytext, NULL);
    return DECIMAL_LITERAL;
}
"."{DIGIT}+([Ee][+-]?{DIGIT}+)? {
    advance_col();
    yylval.dval = strtod(yytext, NULL);
    return DECIMAL_LITERAL;
}
{DIGIT}+[Ee][+-]?{DIGIT}+ {
    advance_col();
    yylval.dval = strtod(yytext, NULL);
    return DECIMAL_LITERAL;
}
{DIGIT}+ {
    advance_col();
    yylval.ival = strtoll(yytext, NULL, 10);
    return INTEGER_LITERAL;
}
{DIGIT}+{IDENT_START}{IDENT_CHAR}* {
    advance_col();
    lex_error_at(tok_line, tok_col, "invalid numeric literal");
    return LEX_ERROR;
}

 /* ========== Identifiers and Keywords ========== */

{IDENT_START}{IDENT_CHAR}* {
    advance_col();
    return check_keyword_or_ident(yytext);
}

 /* ========== Unexpected Characters ========== */

. {
    advance_col();
    char msg[64];
    snprintf(msg, sizeof(msg), "unexpected character '%c'", yytext[0]);
    lex_error_at(tok_line, tok_col, msg);
    return LEX_ERROR;
}

%%

#undef yylex

int yywrap(void) {
    if (sql_lex_state == SSTATE_STRING) {
        lex_error_at(state_start_line, state_start_col,
                     "unterminated string literal");
    } else if (sql_lex_state == SSTATE_DELIM) {
        lex_error_at(state_start_line, state_start_col,
                     "unterminated delimited identifier");
    } else if (sql_lex_state == SSTATE_BLOCK_COMMENT) {
        lex_error_at(state_start_line, state_start_col,
                     "unterminated block comment");
    }
    sql_lex_state = SSTATE_INIT;
    return 1;
}

/* ========== 1-Token Lookahead Wrapper (base_yylex Pattern) ========== */

static bool has_lookahead = false;
static int la_token = 0;
static YYSTYPE la_lval;
static int la_line = 1;
static int la_col = 1;

int yylex(void) {
    int tok;
    if (has_lookahead) {
        has_lookahead = false;
        tok = la_token;
        yylval = la_lval;
        tok_line = la_line;
        tok_col = la_col;
        return tok;
    }

    tok = yylex_raw();
    if (tok == KW_WITH) {
        int saved_line = tok_line;
        int saved_col = tok_col;
        YYSTYPE saved_lval = yylval;
        int next = yylex_raw();
        if (next == KW_ORDINALITY) {
            tok_line = saved_line;
            tok_col = saved_col;
            return KW_WITH_ORDINALITY;
        }
        if (next == KW_TIME) {
            tok_line = saved_line;
            tok_col = saved_col;
            return KW_WITH_TIME;
        }
        has_lookahead = true;
        la_token = next;
        la_lval = yylval;
        la_line = tok_line;
        la_col = tok_col;
        yylval = saved_lval;
        tok_line = saved_line;
        tok_col = saved_col;
    } else if (tok == KW_NOT) {
        int saved_line = tok_line;
        int saved_col = tok_col;
        YYSTYPE saved_lval = yylval;
        int next = yylex_raw();
        if (next == KW_DEFERRABLE) {
            tok_line = saved_line;
            tok_col = saved_col;
            return KW_NOT_DEFERRABLE;
        }
        has_lookahead = true;
        la_token = next;
        la_lval = yylval;
        la_line = tok_line;
        la_col = tok_col;
        yylval = saved_lval;
        tok_line = saved_line;
        tok_col = saved_col;
    }
    return tok;
}

/* ========== Token Name Helper (--tokens) ========== */

static const char *token_name(int tok) {
    static char ch_buf[8];
    if (tok > 0 && tok < 128) {
        snprintf(ch_buf, sizeof(ch_buf), "'%c'", tok);
        return ch_buf;
    }
    switch (tok) {
    case INTEGER_LITERAL: return "INTEGER_LITERAL";
    case DECIMAL_LITERAL: return "DECIMAL_LITERAL";
    case STRING_LITERAL: return "STRING_LITERAL";
    case IDENTIFIER: return "IDENTIFIER";
    case DELIMITED_IDENTIFIER: return "DELIMITED_IDENTIFIER";
    case BIT_STRING_LITERAL: return "BIT_STRING_LITERAL";
    case HEX_STRING_LITERAL: return "HEX_STRING_LITERAL";
    case NE: return "NE";
    case LE: return "LE";
    case GE: return "GE";
    case CONCAT: return "CONCAT";
    case DOUBLE_COLON: return "DOUBLE_COLON";
    case ARROW: return "ARROW";
    case KW_WITH_ORDINALITY: return "KW_WITH_ORDINALITY";
    case KW_WITH_TIME: return "KW_WITH_TIME";
    case KW_NOT_DEFERRABLE: return "KW_NOT_DEFERRABLE";
    case LEX_ERROR: return "LEX_ERROR";
    default:
        for (size_t i = 0; i < NUM_KEYWORDS; i++) {
            if (keywords[i].token == tok) return keywords[i].name;
        }
        return "TOKEN";
    }
}

/* ========== Uniform CLI ========== */

static void usage(const char *prog) {
    fprintf(stderr,
        "Usage: %s [--ast | --dot | --tokens | --help] [file]\n"
        "Parse SQL:1999 source from file or stdin.\n"
        "  --ast     Print indented abstract syntax tree\n"
        "  --dot     Print AST in Graphviz DOT format\n"
        "  --tokens  Print lexical token stream and exit\n"
        "  --help    Show this help message\n",
        prog);
}

int main(int argc, char **argv) {
    enum { MODE_PARSE, MODE_AST, MODE_DOT, MODE_TOKENS } mode = MODE_PARSE;
    const char *path = NULL;

#if defined(YYDEBUG) && YYDEBUG
    if (getenv("YYDEBUG") != NULL) {
        yydebug = 1;
    }
#endif

    for (int i = 1; i < argc; i++) {
        if (strcmp(argv[i], "--help") == 0 || strcmp(argv[i], "-h") == 0) {
            usage(argv[0]);
            return 0;
        } else if (strcmp(argv[i], "--ast") == 0 ||
                   strcmp(argv[i], "-ast") == 0) {
            mode = MODE_AST;
        } else if (strcmp(argv[i], "--dot") == 0) {
            mode = MODE_DOT;
        } else if (strcmp(argv[i], "--tokens") == 0) {
            mode = MODE_TOKENS;
        } else if (argv[i][0] == '-' && argv[i][1] != '\0') {
            fprintf(stderr, "Unknown option: %s\n", argv[i]);
            usage(argv[0]);
            return 2;
        } else if (path == NULL) {
            path = argv[i];
        } else {
            fprintf(stderr, "Unexpected argument: %s\n", argv[i]);
            usage(argv[0]);
            return 2;
        }
    }

    if (mode == MODE_PARSE && getenv("PRINT_AST") != NULL) {
        mode = MODE_AST;
    }

    FILE *fp = NULL;
    if (path != NULL) {
        fp = fopen(path, "r");
        if (!fp) {
            perror(path);
            return 2;
        }
        yyin = fp;
        lex_filename = path;
    } else {
        yyin = stdin;
        lex_filename = "<stdin>";
    }

    int exit_code = 0;
    if (mode == MODE_TOKENS) {
        int tok;
        while ((tok = yylex()) != 0) {
            printf("%d:%d\t%s", tok_line, tok_col, token_name(tok));
            if (tok == IDENTIFIER || tok == DELIMITED_IDENTIFIER ||
                tok == STRING_LITERAL || tok == BIT_STRING_LITERAL ||
                tok == HEX_STRING_LITERAL) {
                printf("\t%s", yylval.sval ? yylval.sval : "");
            } else if (tok == INTEGER_LITERAL) {
                printf("\t%lld", yylval.ival);
            } else if (tok == DECIMAL_LITERAL) {
                printf("\t%g", yylval.dval);
            }
            printf("\n");
        }
        if (lex_errors > 0) exit_code = 1;
    } else {
        int rc = yyparse();
        if (rc != 0 || lex_errors > 0 || parse_errors > 0) {
            exit_code = 1;
        } else if (parsed_ast != NULL) {
            if (mode == MODE_AST) {
                ast_print(parsed_ast, 0);
            } else if (mode == MODE_DOT) {
                ast_print_dot(parsed_ast);
            }
        }
    }

    if (fp) fclose(fp);
    ast_free_all();
    sbuf_free();
    return exit_code;
}
