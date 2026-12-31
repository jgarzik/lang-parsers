%{
/*
 * sql.l - SQL:1999 Lexer
 *
 * POSIX lex lexer for SQL:1999 with efficient case-insensitive keyword matching.
 * Uses a sorted keyword table with binary search instead of character class patterns.
 */

#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <ctype.h>
#include "ast.h"
#include "y.tab.h"

extern int yyparse(void);

int lex_lineno = 1;

/* String buffer for literals */
static char string_buf[65536];
static char *string_buf_ptr;

/* Keyword table entry */
typedef struct {
    const char *name;
    int token;
} Keyword;

/* Sorted keyword table for binary search */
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
    {"BINARY", KW_BINARY},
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
    {"EXEC", KW_EXEC},
    {"EXECUTE", KW_EXECUTE},
    {"EXISTS", KW_EXISTS},
    {"EXIT", KW_EXIT},
    {"EXTERNAL", KW_EXTERNAL},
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
    {"IDENTITY", KW_IDENTITY},
    {"IF", KW_IF},
    {"IMMEDIATE", KW_IMMEDIATE},
    {"IN", KW_IN},
    {"INCREMENT", KW_INCREMENT},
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
    {"MAXVALUE", KW_MAXVALUE},
    {"MIN", KW_MIN},
    {"MINUTE", KW_MINUTE},
    {"MINVALUE", KW_MINVALUE},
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
    {"NOCYCLE", KW_NOCYCLE},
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
    {"PERCENTILE_CONT", KW_PERCENTILE_CONT},
    {"PERCENTILE_DISC", KW_PERCENTILE_DISC},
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
    {"RESTART", KW_RESTART},
    {"RESTRICT", KW_RESTRICT},
    {"RESULT", KW_RESULT},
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
    {"WHENEVER", KW_WHENEVER},
    {"WHERE", KW_WHERE},
    {"WHILE", KW_WHILE},
    {"WINDOW", KW_WINDOW},
    {"WITH", KW_WITH},
    {"WITHIN", KW_WITHIN},
    {"WITHOUT", KW_WITHOUT},
    {"WORK", KW_WORK},
    {"WRITE", KW_WRITE},
    {"YEAR", KW_YEAR},
    {"ZONE", KW_ZONE},
};

#define NUM_KEYWORDS (sizeof(keywords) / sizeof(keywords[0]))

/* Binary search for keyword */
static int keyword_lookup(const char *name) {
    int lo = 0, hi = NUM_KEYWORDS - 1;
    while (lo <= hi) {
        int mid = (lo + hi) / 2;
        int cmp = strcmp(name, keywords[mid].name);
        if (cmp == 0) return keywords[mid].token;
        if (cmp < 0) hi = mid - 1;
        else lo = mid + 1;
    }
    return 0;  /* Not a keyword */
}

/* Check if identifier is a keyword (case-insensitive) */
static int check_keyword_or_ident(const char *text) {
    char upper[256];
    int i;
    for (i = 0; text[i] && i < 255; i++)
        upper[i] = toupper((unsigned char)text[i]);
    upper[i] = '\0';

    int token = keyword_lookup(upper);
    if (token != 0) return token;

    /* Not a keyword - return as identifier, preserving original case */
    yylval.sval = strdup(text);
    return IDENTIFIER;
}

%}

%x STRING_LIT DELIM_IDENT SINGLE_COMMENT BLOCK_COMMENT

DIGIT       [0-9]
LETTER      [A-Za-z]
IDENT_START [A-Za-z_]
IDENT_CHAR  [A-Za-z0-9_]

%%

 /* ========== Whitespace and Newlines ========== */

[ \t\r\f]+      { /* Skip whitespace */ }
\n              { lex_lineno++; }

 /* ========== Comments ========== */

"--"            { BEGIN(SINGLE_COMMENT); }
<SINGLE_COMMENT>[^\n]*  { /* Consume comment */ }
<SINGLE_COMMENT>\n      { lex_lineno++; BEGIN(INITIAL); }

"/*"            { BEGIN(BLOCK_COMMENT); }
<BLOCK_COMMENT>"*/"     { BEGIN(INITIAL); }
<BLOCK_COMMENT>\n       { lex_lineno++; }
<BLOCK_COMMENT>.        { /* Consume */ }

 /* ========== Multi-character Operators ========== */

"<>"            { return NE; }
"!="            { return NE; }
"<="            { return LE; }
">="            { return GE; }
"||"            { return CONCAT; }
"::"            { return DOUBLE_COLON; }
".."            { return DOUBLE_PERIOD; }
"->"            { return ARROW; }

 /* ========== Single-character Operators ========== */

"="             { return '='; }
"<"             { return '<'; }
">"             { return '>'; }
"+"             { return '+'; }
"-"             { return '-'; }
"*"             { return '*'; }
"/"             { return '/'; }
"%"             { return '%'; }
"("             { return '('; }
")"             { return ')'; }
"["             { return '['; }
"]"             { return ']'; }
","             { return ','; }
";"             { return ';'; }
"."             { return '.'; }
":"             { return ':'; }
"?"             { return '?'; }

 /* ========== String Literals ========== */

\'              { string_buf_ptr = string_buf; BEGIN(STRING_LIT); }
<STRING_LIT>\'\'  { *string_buf_ptr++ = '\''; }
<STRING_LIT>\'    { *string_buf_ptr = '\0'; yylval.sval = strdup(string_buf); BEGIN(INITIAL); return STRING_LITERAL; }
<STRING_LIT>\n    { *string_buf_ptr++ = '\n'; lex_lineno++; }
<STRING_LIT>.     { *string_buf_ptr++ = yytext[0]; }

 /* ========== Delimited Identifiers (double-quoted) ========== */

\"              { string_buf_ptr = string_buf; BEGIN(DELIM_IDENT); }
<DELIM_IDENT>\"\" { *string_buf_ptr++ = '"'; }
<DELIM_IDENT>\"   { *string_buf_ptr = '\0'; yylval.sval = strdup(string_buf); BEGIN(INITIAL); return DELIMITED_IDENTIFIER; }
<DELIM_IDENT>\n   { *string_buf_ptr++ = '\n'; lex_lineno++; }
<DELIM_IDENT>.    { *string_buf_ptr++ = yytext[0]; }

 /* ========== National String Literals ========== */

[Nn]\'          { string_buf_ptr = string_buf; BEGIN(STRING_LIT); }

 /* ========== Bit String Literals ========== */

[Bb]\'[01]*\'   { yylval.sval = strdup(yytext + 2); yylval.sval[strlen(yylval.sval)-1] = '\0'; return BIT_STRING_LITERAL; }

 /* ========== Hex String Literals ========== */

[Xx]\'[0-9A-Fa-f]*\' { yylval.sval = strdup(yytext + 2); yylval.sval[strlen(yylval.sval)-1] = '\0'; return HEX_STRING_LITERAL; }

 /* ========== Numeric Literals ========== */

{DIGIT}+"."{DIGIT}*([Ee][+-]?{DIGIT}+)?  { yylval.dval = strtod(yytext, NULL); return DECIMAL_LITERAL; }
"."{DIGIT}+([Ee][+-]?{DIGIT}+)?          { yylval.dval = strtod(yytext, NULL); return DECIMAL_LITERAL; }
{DIGIT}+[Ee][+-]?{DIGIT}+                { yylval.dval = strtod(yytext, NULL); return DECIMAL_LITERAL; }
{DIGIT}+                                  { yylval.ival = strtoll(yytext, NULL, 10); return INTEGER_LITERAL; }

 /* ========== Identifiers and Keywords ========== */

{IDENT_START}{IDENT_CHAR}*  { return check_keyword_or_ident(yytext); }

 /* ========== Error handling ========== */

.               { fprintf(stderr, "Error: unexpected character '%c' on line %d\n", yytext[0], lex_lineno); }

%%

int yywrap(void) {
    return 1;
}

/* Main function - embedded in lexer */
extern AstNode *parsed_ast;
#if defined(YYDEBUG) && YYDEBUG
extern int yydebug;
#endif

int main(int argc, char **argv) {
#if defined(YYDEBUG) && YYDEBUG
    if (getenv("YYDEBUG") != NULL) {
        yydebug = 1;
    }
#endif
    int result = yyparse();
    if (result == 0 && parsed_ast != NULL) {
        if ((argc > 1 && strcmp(argv[1], "-ast") == 0) ||
            getenv("PRINT_AST") != NULL) {
            ast_print(parsed_ast, 0);
        }
    }
    return result;
}
