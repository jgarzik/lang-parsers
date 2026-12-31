/*
 * c.y - POSIX yacc grammar for C99 syntax
 *
 * This grammar demonstrates POSIX yacc features including:
 * - %{ %} C code in declarations section
 * - %union for semantic value types
 * - %token with explicit token numbers
 * - %left, %right, %nonassoc for precedence
 * - %type <tag> for non-terminal types
 * - %start to specify start symbol
 *
 * Usage: yacc -d c.y && lex c.l && cc y.tab.c lex.yy.c ast.c -o parser
 */

%{
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <stdbool.h>
#include "ast.h"

extern int yylex(void);
extern int lex_lineno;

void yyerror(const char *s);

/* Global to hold the parsed AST */
AstNode *parsed_ast = NULL;
%}

/* ========== Semantic Value Union ========== */
%union {
    long long ival;
    double dval;
    char *sval;
    AstNode *node;
    AstList *list;
    Operator op;
    int quals;  /* type qualifier bitmask */
}

/* ========== Token Declarations ========== */
%token <sval> IDENTIFIER 258
%token <ival> INTEGER_CONSTANT 259
%token <dval> FLOAT_CONSTANT 260
%token <ival> CHAR_CONSTANT 261
%token <sval> STRING_LITERAL 262

/* Keywords - explicit token numbers 300-340 */
%token KW_AUTO 300
%token KW_BREAK 301
%token KW_CASE 302
%token KW_CHAR 303
%token KW_CONST 304
%token KW_CONTINUE 305
%token KW_DEFAULT 306
%token KW_DO 307
%token KW_DOUBLE 308
%token KW_ELSE 309
%token KW_ENUM 310
%token KW_EXTERN 311
%token KW_FLOAT 312
%token KW_FOR 313
%token KW_GOTO 314
%token KW_IF 315
%token KW_INLINE 316
%token KW_INT 317
%token KW_LONG 318
%token KW_REGISTER 319
%token KW_RESTRICT 320
%token KW_RETURN 321
%token KW_SHORT 322
%token KW_SIGNED 323
%token KW_SIZEOF 324
%token KW_STATIC 325
%token KW_STRUCT 326
%token KW_SWITCH 327
%token KW_TYPEDEF 328
%token KW_UNION 329
%token KW_UNSIGNED 330
%token KW_VOID 331
%token KW_VOLATILE 332
%token KW_WHILE 333
%token KW_BOOL 334
%token KW_COMPLEX 335
%token KW_IMAGINARY 336

/* Operators - explicit token numbers 400-425 */
%token ELLIPSIS 400
%token LEFT_ASSIGN 401
%token RIGHT_ASSIGN 402
%token ADD_ASSIGN 403
%token SUB_ASSIGN 404
%token MUL_ASSIGN 405
%token DIV_ASSIGN 406
%token MOD_ASSIGN 407
%token AND_ASSIGN 408
%token XOR_ASSIGN 409
%token OR_ASSIGN 410
%token LEFT_OP 411
%token RIGHT_OP 412
%token LE_OP 413
%token GE_OP 414
%token EQ_OP 415
%token NE_OP 416
%token AND_OP 417
%token OR_OP 418
%token INC_OP 419
%token DEC_OP 420
%token PTR_OP 421

/* ========== Operator Precedence (lowest to highest) ========== */
%right '=' ADD_ASSIGN SUB_ASSIGN MUL_ASSIGN DIV_ASSIGN MOD_ASSIGN LEFT_ASSIGN RIGHT_ASSIGN AND_ASSIGN XOR_ASSIGN OR_ASSIGN
%right '?' ':'
%left OR_OP
%left AND_OP
%left '|'
%left '^'
%left '&'
%left EQ_OP NE_OP
%left '<' '>' LE_OP GE_OP
%left LEFT_OP RIGHT_OP
%left '+' '-'
%left '*' '/' '%'
%right UNARY
%left INC_OP DEC_OP '(' '[' '.' PTR_OP

/* Resolve dangling else: shift ELSE over reduce */
%nonassoc LOWER_THAN_ELSE
%nonassoc KW_ELSE

/* ========== Start Symbol ========== */
%start translation_unit

/* ========== Non-terminal Types ========== */
%type <node> translation_unit external_declaration function_definition
%type <node> declaration declaration_specifiers init_declarator
%type <node> storage_class_specifier type_specifier type_qualifier function_specifier
%type <node> struct_or_union_specifier enum_specifier
%type <node> struct_declaration struct_declarator
%type <node> enumerator
%type <node> declarator direct_declarator pointer
%type <node> parameter_declaration
%type <node> abstract_declarator direct_abstract_declarator
%type <node> type_name
%type <node> initializer designator
%type <node> statement labeled_statement compound_statement expression_statement
%type <node> selection_statement iteration_statement jump_statement
%type <node> block_item
%type <node> expression assignment_expression conditional_expression
%type <node> logical_or_expression logical_and_expression inclusive_or_expression
%type <node> exclusive_or_expression and_expression equality_expression
%type <node> relational_expression shift_expression additive_expression
%type <node> multiplicative_expression cast_expression unary_expression
%type <node> postfix_expression primary_expression
%type <node> constant string_literal

%type <list> declaration_specifiers_list specifier_qualifier_list
%type <list> init_declarator_list struct_declaration_list struct_declarator_list
%type <list> enumerator_list parameter_type_list parameter_list
%type <list> identifier_list argument_expression_list
%type <list> initializer_list designation_opt designator_list
%type <list> block_item_list

%type <op> assignment_operator unary_operator
%type <quals> type_qualifier_list

%%

/* ========== External Definitions ========== */

translation_unit
    : external_declaration
        { $$ = ast_translation_unit(ast_list_single($1)); parsed_ast = $$; }
    | translation_unit external_declaration
        {
            ast_list_append($1->data.trans_unit.decls, $2);
            $$ = $1;
            parsed_ast = $$;
        }
    ;

external_declaration
    : function_definition       { $$ = $1; }
    | declaration               { $$ = $1; }
    ;

function_definition
    : declaration_specifiers_list declarator compound_statement
        { $$ = ast_func_def($1, $2, $3); }
    ;

/* ========== Declarations ========== */

declaration
    : declaration_specifiers_list ';'
        { $$ = ast_decl($1, ast_list_new()); }
    | declaration_specifiers_list init_declarator_list ';'
        { $$ = ast_decl($1, $2); }
    ;

declaration_specifiers_list
    : declaration_specifiers
        { $$ = ast_list_single($1); }
    | declaration_specifiers_list declaration_specifiers
        { ast_list_append($1, $2); $$ = $1; }
    ;

declaration_specifiers
    : storage_class_specifier   { $$ = $1; }
    | type_specifier            { $$ = $1; }
    | type_qualifier            { $$ = $1; }
    | function_specifier        { $$ = $1; }
    ;

init_declarator_list
    : init_declarator
        { $$ = ast_list_single($1); }
    | init_declarator_list ',' init_declarator
        { ast_list_append($1, $3); $$ = $1; }
    ;

init_declarator
    : declarator
        { $$ = ast_init_declarator($1, NULL); }
    | declarator '=' initializer
        { $$ = ast_init_declarator($1, $3); }
    ;

/* ========== Storage Class Specifiers ========== */

storage_class_specifier
    : KW_TYPEDEF    { $$ = ast_storage_class(SC_TYPEDEF); }
    | KW_EXTERN     { $$ = ast_storage_class(SC_EXTERN); }
    | KW_STATIC     { $$ = ast_storage_class(SC_STATIC); }
    | KW_AUTO       { $$ = ast_storage_class(SC_AUTO); }
    | KW_REGISTER   { $$ = ast_storage_class(SC_REGISTER); }
    ;

/* ========== Type Specifiers ========== */

type_specifier
    : KW_VOID       { $$ = ast_type_spec(TS_VOID, NULL, NULL); }
    | KW_CHAR       { $$ = ast_type_spec(TS_CHAR, NULL, NULL); }
    | KW_SHORT      { $$ = ast_type_spec(TS_SHORT, NULL, NULL); }
    | KW_INT        { $$ = ast_type_spec(TS_INT, NULL, NULL); }
    | KW_LONG       { $$ = ast_type_spec(TS_LONG, NULL, NULL); }
    | KW_FLOAT      { $$ = ast_type_spec(TS_FLOAT, NULL, NULL); }
    | KW_DOUBLE     { $$ = ast_type_spec(TS_DOUBLE, NULL, NULL); }
    | KW_SIGNED     { $$ = ast_type_spec(TS_SIGNED, NULL, NULL); }
    | KW_UNSIGNED   { $$ = ast_type_spec(TS_UNSIGNED, NULL, NULL); }
    | KW_BOOL       { $$ = ast_type_spec(TS_BOOL, NULL, NULL); }
    | KW_COMPLEX    { $$ = ast_type_spec(TS_COMPLEX, NULL, NULL); }
    | KW_IMAGINARY  { $$ = ast_type_spec(TS_IMAGINARY, NULL, NULL); }
    | struct_or_union_specifier { $$ = $1; }
    | enum_specifier            { $$ = $1; }
    ;

/* ========== Struct/Union Specifiers ========== */

struct_or_union_specifier
    : KW_STRUCT IDENTIFIER '{' struct_declaration_list '}'
        { $$ = ast_type_spec(TS_STRUCT, $2, ast_struct_spec($2, $4)); free($2); }
    | KW_STRUCT '{' struct_declaration_list '}'
        { $$ = ast_type_spec(TS_STRUCT, NULL, ast_struct_spec(NULL, $3)); }
    | KW_STRUCT IDENTIFIER
        { $$ = ast_type_spec(TS_STRUCT, $2, ast_struct_spec($2, NULL)); free($2); }
    | KW_UNION IDENTIFIER '{' struct_declaration_list '}'
        { $$ = ast_type_spec(TS_UNION, $2, ast_union_spec($2, $4)); free($2); }
    | KW_UNION '{' struct_declaration_list '}'
        { $$ = ast_type_spec(TS_UNION, NULL, ast_union_spec(NULL, $3)); }
    | KW_UNION IDENTIFIER
        { $$ = ast_type_spec(TS_UNION, $2, ast_union_spec($2, NULL)); free($2); }
    ;

struct_declaration_list
    : struct_declaration
        { $$ = ast_list_single($1); }
    | struct_declaration_list struct_declaration
        { ast_list_append($1, $2); $$ = $1; }
    ;

struct_declaration
    : specifier_qualifier_list struct_declarator_list ';'
        { $$ = ast_struct_decl($1, $2); }
    | specifier_qualifier_list ';'
        { $$ = ast_struct_decl($1, ast_list_new()); }
    ;

specifier_qualifier_list
    : type_specifier
        { $$ = ast_list_single($1); }
    | type_specifier specifier_qualifier_list
        { $$ = ast_list_single($1); ast_list_append_list($$, $2); }
    | type_qualifier
        { $$ = ast_list_single($1); }
    | type_qualifier specifier_qualifier_list
        { $$ = ast_list_single($1); ast_list_append_list($$, $2); }
    ;

struct_declarator_list
    : struct_declarator
        { $$ = ast_list_single($1); }
    | struct_declarator_list ',' struct_declarator
        { ast_list_append($1, $3); $$ = $1; }
    ;

struct_declarator
    : declarator
        { $$ = ast_field_decl($1, NULL); }
    | ':' conditional_expression
        { $$ = ast_field_decl(NULL, $2); }
    | declarator ':' conditional_expression
        { $$ = ast_field_decl($1, $3); }
    ;

/* ========== Enum Specifiers ========== */

enum_specifier
    : KW_ENUM IDENTIFIER '{' enumerator_list '}'
        { $$ = ast_type_spec(TS_ENUM, $2, ast_enum_spec($2, $4)); free($2); }
    | KW_ENUM IDENTIFIER '{' enumerator_list ',' '}'
        { $$ = ast_type_spec(TS_ENUM, $2, ast_enum_spec($2, $4)); free($2); }
    | KW_ENUM '{' enumerator_list '}'
        { $$ = ast_type_spec(TS_ENUM, NULL, ast_enum_spec(NULL, $3)); }
    | KW_ENUM '{' enumerator_list ',' '}'
        { $$ = ast_type_spec(TS_ENUM, NULL, ast_enum_spec(NULL, $3)); }
    | KW_ENUM IDENTIFIER
        { $$ = ast_type_spec(TS_ENUM, $2, ast_enum_spec($2, NULL)); free($2); }
    ;

enumerator_list
    : enumerator
        { $$ = ast_list_single($1); }
    | enumerator_list ',' enumerator
        { ast_list_append($1, $3); $$ = $1; }
    ;

enumerator
    : IDENTIFIER
        { $$ = ast_enumerator($1, NULL); free($1); }
    | IDENTIFIER '=' conditional_expression
        { $$ = ast_enumerator($1, $3); free($1); }
    ;

/* ========== Type Qualifiers ========== */

type_qualifier
    : KW_CONST      { $$ = ast_type_qual(TQ_CONST); }
    | KW_VOLATILE   { $$ = ast_type_qual(TQ_VOLATILE); }
    | KW_RESTRICT   { $$ = ast_type_qual(TQ_RESTRICT); }
    ;

/* ========== Function Specifier ========== */

function_specifier
    : KW_INLINE     { $$ = ast_func_spec(); }
    ;

/* ========== Declarators ========== */

declarator
    : pointer direct_declarator
        {
            /* Apply pointer to the innermost declarator */
            AstNode *p = $1;
            while (p->data.pointer.pointee != NULL) {
                p = p->data.pointer.pointee;
            }
            p->data.pointer.pointee = $2;
            $$ = $1;
        }
    | direct_declarator
        { $$ = $1; }
    ;

direct_declarator
    : IDENTIFIER
        { $$ = ast_name($1); free($1); }
    | '(' declarator ')'
        { $$ = $2; }
    /* Basic array declarators */
    | direct_declarator '[' ']'
        { $$ = ast_array_decl($1, NULL, false, 0, false); }
    | direct_declarator '[' conditional_expression ']'
        { $$ = ast_array_decl($1, $3, false, 0, false); }
    /* C99 VLA star: [*] */
    | direct_declarator '[' '*' ']'
        { $$ = ast_array_decl($1, NULL, false, 0, true); }
    /* C99 static in array parameter: [static expr] */
    | direct_declarator '[' KW_STATIC conditional_expression ']'
        { $$ = ast_array_decl($1, $4, true, 0, false); }
    /* C99 static with qualifiers: [static const expr] */
    | direct_declarator '[' KW_STATIC type_qualifier_list conditional_expression ']'
        { $$ = ast_array_decl($1, $5, true, $4, false); }
    /* C99 qualifiers only: [const] */
    | direct_declarator '[' type_qualifier_list ']'
        { $$ = ast_array_decl($1, NULL, false, $3, false); }
    /* C99 qualifiers with expression: [const expr] */
    | direct_declarator '[' type_qualifier_list conditional_expression ']'
        { $$ = ast_array_decl($1, $4, false, $3, false); }
    /* C99 qualifiers with static: [const static expr] */
    | direct_declarator '[' type_qualifier_list KW_STATIC conditional_expression ']'
        { $$ = ast_array_decl($1, $5, true, $3, false); }
    /* C99 qualifiers with VLA star: [const *] */
    | direct_declarator '[' type_qualifier_list '*' ']'
        { $$ = ast_array_decl($1, NULL, false, $3, true); }
    /* Function declarators */
    | direct_declarator '(' parameter_type_list ')'
        { $$ = ast_func_declarator($1, $3, false); }
    | direct_declarator '(' ')'
        { $$ = ast_func_declarator($1, ast_list_new(), false); }
    | direct_declarator '(' identifier_list ')'
        { $$ = ast_func_declarator($1, $3, false); }
    ;

pointer
    : '*'
        { $$ = ast_pointer(0, NULL); }
    | '*' type_qualifier_list
        { $$ = ast_pointer($2, NULL); }
    | '*' pointer
        { $$ = ast_pointer(0, $2); }
    | '*' type_qualifier_list pointer
        { $$ = ast_pointer($2, $3); }
    ;

type_qualifier_list
    : type_qualifier
        { $$ = $1->data.type_qual.quals; }
    | type_qualifier_list type_qualifier
        { $$ = $1 | $2->data.type_qual.quals; }
    ;

/* ========== Parameter Type List ========== */

parameter_type_list
    : parameter_list
        { $$ = $1; }
    | parameter_list ',' ELLIPSIS
        {
            ast_list_append($1, ast_ellipsis_param());
            $$ = $1;
        }
    ;

parameter_list
    : parameter_declaration
        { $$ = ast_list_single($1); }
    | parameter_list ',' parameter_declaration
        { ast_list_append($1, $3); $$ = $1; }
    ;

parameter_declaration
    : declaration_specifiers_list declarator
        { $$ = ast_param($1, $2); }
    | declaration_specifiers_list abstract_declarator
        { $$ = ast_param($1, $2); }
    | declaration_specifiers_list
        { $$ = ast_param($1, NULL); }
    ;

identifier_list
    : IDENTIFIER
        { $$ = ast_list_single(ast_name($1)); free($1); }
    | identifier_list ',' IDENTIFIER
        { ast_list_append($1, ast_name($3)); free($3); $$ = $1; }
    ;

/* ========== Type Name ========== */

type_name
    : specifier_qualifier_list
        { $$ = ast_type_name($1, NULL); }
    | specifier_qualifier_list abstract_declarator
        { $$ = ast_type_name($1, $2); }
    ;

abstract_declarator
    : pointer
        { $$ = $1; }
    | direct_abstract_declarator
        { $$ = $1; }
    | pointer direct_abstract_declarator
        {
            AstNode *p = $1;
            while (p->data.pointer.pointee != NULL) {
                p = p->data.pointer.pointee;
            }
            p->data.pointer.pointee = $2;
            $$ = $1;
        }
    ;

direct_abstract_declarator
    : '(' abstract_declarator ')'
        { $$ = $2; }
    /* Basic array abstract declarators */
    | '[' ']'
        { $$ = ast_array_decl(NULL, NULL, false, 0, false); }
    | '[' conditional_expression ']'
        { $$ = ast_array_decl(NULL, $2, false, 0, false); }
    | direct_abstract_declarator '[' ']'
        { $$ = ast_array_decl($1, NULL, false, 0, false); }
    | direct_abstract_declarator '[' conditional_expression ']'
        { $$ = ast_array_decl($1, $3, false, 0, false); }
    /* C99 VLA star: [*] */
    | '[' '*' ']'
        { $$ = ast_array_decl(NULL, NULL, false, 0, true); }
    | direct_abstract_declarator '[' '*' ']'
        { $$ = ast_array_decl($1, NULL, false, 0, true); }
    /* C99 static in array parameter: [static expr] */
    | '[' KW_STATIC conditional_expression ']'
        { $$ = ast_array_decl(NULL, $3, true, 0, false); }
    | direct_abstract_declarator '[' KW_STATIC conditional_expression ']'
        { $$ = ast_array_decl($1, $4, true, 0, false); }
    /* C99 static with qualifiers: [static const expr] */
    | '[' KW_STATIC type_qualifier_list conditional_expression ']'
        { $$ = ast_array_decl(NULL, $4, true, $3, false); }
    | direct_abstract_declarator '[' KW_STATIC type_qualifier_list conditional_expression ']'
        { $$ = ast_array_decl($1, $5, true, $4, false); }
    /* C99 qualifiers only: [const] */
    | '[' type_qualifier_list ']'
        { $$ = ast_array_decl(NULL, NULL, false, $2, false); }
    | direct_abstract_declarator '[' type_qualifier_list ']'
        { $$ = ast_array_decl($1, NULL, false, $3, false); }
    /* C99 qualifiers with expression: [const expr] */
    | '[' type_qualifier_list conditional_expression ']'
        { $$ = ast_array_decl(NULL, $3, false, $2, false); }
    | direct_abstract_declarator '[' type_qualifier_list conditional_expression ']'
        { $$ = ast_array_decl($1, $4, false, $3, false); }
    /* C99 qualifiers with static: [const static expr] */
    | '[' type_qualifier_list KW_STATIC conditional_expression ']'
        { $$ = ast_array_decl(NULL, $4, true, $2, false); }
    | direct_abstract_declarator '[' type_qualifier_list KW_STATIC conditional_expression ']'
        { $$ = ast_array_decl($1, $5, true, $3, false); }
    /* C99 qualifiers with VLA star: [const *] */
    | '[' type_qualifier_list '*' ']'
        { $$ = ast_array_decl(NULL, NULL, false, $2, true); }
    | direct_abstract_declarator '[' type_qualifier_list '*' ']'
        { $$ = ast_array_decl($1, NULL, false, $3, true); }
    /* Function abstract declarators */
    | '(' ')'
        { $$ = ast_func_declarator(NULL, ast_list_new(), false); }
    | '(' parameter_type_list ')'
        { $$ = ast_func_declarator(NULL, $2, false); }
    | direct_abstract_declarator '(' ')'
        { $$ = ast_func_declarator($1, ast_list_new(), false); }
    | direct_abstract_declarator '(' parameter_type_list ')'
        { $$ = ast_func_declarator($1, $3, false); }
    ;

/* ========== Initializers ========== */

initializer
    : assignment_expression
        { $$ = $1; }
    | '{' initializer_list '}'
        { $$ = ast_init_list($2); }
    | '{' initializer_list ',' '}'
        { $$ = ast_init_list($2); }
    ;

initializer_list
    : designation_opt initializer
        {
            $$ = ast_list_new();
            if ($1 && $1->count > 0) {
                ast_list_append($$, ast_designation($1, $2));
            } else {
                ast_list_append($$, $2);
            }
        }
    | initializer_list ',' designation_opt initializer
        {
            if ($3 && $3->count > 0) {
                ast_list_append($1, ast_designation($3, $4));
            } else {
                ast_list_append($1, $4);
            }
            $$ = $1;
        }
    ;

designation_opt
    : /* empty */           { $$ = ast_list_new(); }
    | designator_list '='   { $$ = $1; }
    ;

designator_list
    : designator
        { $$ = ast_list_single($1); }
    | designator_list designator
        { ast_list_append($1, $2); $$ = $1; }
    ;

designator
    : '[' conditional_expression ']'
        { $$ = ast_designator_index($2); }
    | '.' IDENTIFIER
        { $$ = ast_designator_field($2); free($2); }
    ;

/* ========== Statements ========== */

statement
    : labeled_statement     { $$ = $1; }
    | compound_statement    { $$ = $1; }
    | expression_statement  { $$ = $1; }
    | selection_statement   { $$ = $1; }
    | iteration_statement   { $$ = $1; }
    | jump_statement        { $$ = $1; }
    ;

labeled_statement
    : IDENTIFIER ':' statement
        { $$ = ast_labeled_stmt($1, $3); free($1); }
    | KW_CASE conditional_expression ':' statement
        { $$ = ast_case_stmt($2, $4); }
    | KW_DEFAULT ':' statement
        { $$ = ast_default_stmt($3); }
    ;

compound_statement
    : '{' '}'
        { $$ = ast_compound(ast_list_new()); }
    | '{' block_item_list '}'
        { $$ = ast_compound($2); }
    ;

block_item_list
    : block_item
        { $$ = ast_list_single($1); }
    | block_item_list block_item
        { ast_list_append($1, $2); $$ = $1; }
    ;

block_item
    : declaration   { $$ = $1; }
    | statement     { $$ = $1; }
    ;

expression_statement
    : ';'
        { $$ = ast_empty_stmt(); }
    | expression ';'
        { $$ = ast_expr_stmt($1); }
    ;

selection_statement
    : KW_IF '(' expression ')' statement %prec LOWER_THAN_ELSE
        { $$ = ast_if_stmt($3, $5, NULL); }
    | KW_IF '(' expression ')' statement KW_ELSE statement
        { $$ = ast_if_stmt($3, $5, $7); }
    | KW_SWITCH '(' expression ')' statement
        { $$ = ast_switch_stmt($3, $5); }
    ;

iteration_statement
    : KW_WHILE '(' expression ')' statement
        { $$ = ast_while_stmt($3, $5); }
    | KW_DO statement KW_WHILE '(' expression ')' ';'
        { $$ = ast_do_while_stmt($2, $5); }
    | KW_FOR '(' expression_statement expression_statement ')' statement
        { $$ = ast_for_stmt($3, $4, NULL, $6); }
    | KW_FOR '(' expression_statement expression_statement expression ')' statement
        { $$ = ast_for_stmt($3, $4, $5, $7); }
    | KW_FOR '(' declaration expression_statement ')' statement
        { $$ = ast_for_stmt($3, $4, NULL, $6); }
    | KW_FOR '(' declaration expression_statement expression ')' statement
        { $$ = ast_for_stmt($3, $4, $5, $7); }
    ;

jump_statement
    : KW_GOTO IDENTIFIER ';'
        { $$ = ast_goto_stmt($2); free($2); }
    | KW_CONTINUE ';'
        { $$ = ast_continue_stmt(); }
    | KW_BREAK ';'
        { $$ = ast_break_stmt(); }
    | KW_RETURN ';'
        { $$ = ast_return_stmt(NULL); }
    | KW_RETURN expression ';'
        { $$ = ast_return_stmt($2); }
    ;

/* ========== Expressions ========== */

expression
    : assignment_expression
        { $$ = $1; }
    | expression ',' assignment_expression
        { $$ = ast_comma($1, $3); }
    ;

assignment_expression
    : conditional_expression
        { $$ = $1; }
    | unary_expression assignment_operator assignment_expression
        { $$ = ast_assign_expr($2, $1, $3); }
    ;

assignment_operator
    : '='           { $$ = OP_ASSIGN; }
    | MUL_ASSIGN    { $$ = OP_MUL_ASSIGN; }
    | DIV_ASSIGN    { $$ = OP_DIV_ASSIGN; }
    | MOD_ASSIGN    { $$ = OP_MOD_ASSIGN; }
    | ADD_ASSIGN    { $$ = OP_ADD_ASSIGN; }
    | SUB_ASSIGN    { $$ = OP_SUB_ASSIGN; }
    | LEFT_ASSIGN   { $$ = OP_LSHIFT_ASSIGN; }
    | RIGHT_ASSIGN  { $$ = OP_RSHIFT_ASSIGN; }
    | AND_ASSIGN    { $$ = OP_AND_ASSIGN; }
    | XOR_ASSIGN    { $$ = OP_XOR_ASSIGN; }
    | OR_ASSIGN     { $$ = OP_OR_ASSIGN; }
    ;

conditional_expression
    : logical_or_expression
        { $$ = $1; }
    | logical_or_expression '?' expression ':' conditional_expression
        { $$ = ast_ternary($1, $3, $5); }
    ;

logical_or_expression
    : logical_and_expression
        { $$ = $1; }
    | logical_or_expression OR_OP logical_and_expression
        { $$ = ast_binop(OP_OR, $1, $3); }
    ;

logical_and_expression
    : inclusive_or_expression
        { $$ = $1; }
    | logical_and_expression AND_OP inclusive_or_expression
        { $$ = ast_binop(OP_AND, $1, $3); }
    ;

inclusive_or_expression
    : exclusive_or_expression
        { $$ = $1; }
    | inclusive_or_expression '|' exclusive_or_expression
        { $$ = ast_binop(OP_BITOR, $1, $3); }
    ;

exclusive_or_expression
    : and_expression
        { $$ = $1; }
    | exclusive_or_expression '^' and_expression
        { $$ = ast_binop(OP_BITXOR, $1, $3); }
    ;

and_expression
    : equality_expression
        { $$ = $1; }
    | and_expression '&' equality_expression
        { $$ = ast_binop(OP_BITAND, $1, $3); }
    ;

equality_expression
    : relational_expression
        { $$ = $1; }
    | equality_expression EQ_OP relational_expression
        { $$ = ast_binop(OP_EQ, $1, $3); }
    | equality_expression NE_OP relational_expression
        { $$ = ast_binop(OP_NE, $1, $3); }
    ;

relational_expression
    : shift_expression
        { $$ = $1; }
    | relational_expression '<' shift_expression
        { $$ = ast_binop(OP_LT, $1, $3); }
    | relational_expression '>' shift_expression
        { $$ = ast_binop(OP_GT, $1, $3); }
    | relational_expression LE_OP shift_expression
        { $$ = ast_binop(OP_LE, $1, $3); }
    | relational_expression GE_OP shift_expression
        { $$ = ast_binop(OP_GE, $1, $3); }
    ;

shift_expression
    : additive_expression
        { $$ = $1; }
    | shift_expression LEFT_OP additive_expression
        { $$ = ast_binop(OP_LSHIFT, $1, $3); }
    | shift_expression RIGHT_OP additive_expression
        { $$ = ast_binop(OP_RSHIFT, $1, $3); }
    ;

additive_expression
    : multiplicative_expression
        { $$ = $1; }
    | additive_expression '+' multiplicative_expression
        { $$ = ast_binop(OP_ADD, $1, $3); }
    | additive_expression '-' multiplicative_expression
        { $$ = ast_binop(OP_SUB, $1, $3); }
    ;

multiplicative_expression
    : cast_expression
        { $$ = $1; }
    | multiplicative_expression '*' cast_expression
        { $$ = ast_binop(OP_MUL, $1, $3); }
    | multiplicative_expression '/' cast_expression
        { $$ = ast_binop(OP_DIV, $1, $3); }
    | multiplicative_expression '%' cast_expression
        { $$ = ast_binop(OP_MOD, $1, $3); }
    ;

cast_expression
    : unary_expression
        { $$ = $1; }
    | '(' type_name ')' cast_expression
        { $$ = ast_cast($2, $4); }
    ;

unary_expression
    : postfix_expression
        { $$ = $1; }
    | INC_OP unary_expression
        { $$ = ast_unaryop(OP_PREINC, $2); }
    | DEC_OP unary_expression
        { $$ = ast_unaryop(OP_PREDEC, $2); }
    | unary_operator cast_expression %prec UNARY
        { $$ = ast_unaryop($1, $2); }
    | KW_SIZEOF unary_expression
        { $$ = ast_sizeof_expr($2); }
    | KW_SIZEOF '(' type_name ')'
        { $$ = ast_sizeof_type($3); }
    ;

unary_operator
    : '&'   { $$ = OP_ADDROF; }
    | '*'   { $$ = OP_DEREF; }
    | '+'   { $$ = OP_POS; }
    | '-'   { $$ = OP_NEG; }
    | '~'   { $$ = OP_BITNOT; }
    | '!'   { $$ = OP_NOT; }
    ;

postfix_expression
    : primary_expression
        { $$ = $1; }
    | postfix_expression '[' expression ']'
        { $$ = ast_subscript($1, $3); }
    | postfix_expression '(' ')'
        { $$ = ast_call($1, ast_list_new()); }
    | postfix_expression '(' argument_expression_list ')'
        { $$ = ast_call($1, $3); }
    | postfix_expression '.' IDENTIFIER
        { $$ = ast_member($1, $3); free($3); }
    | postfix_expression PTR_OP IDENTIFIER
        { $$ = ast_ptrmember($1, $3); free($3); }
    | postfix_expression INC_OP
        { $$ = ast_unaryop(OP_POSTINC, $1); }
    | postfix_expression DEC_OP
        { $$ = ast_unaryop(OP_POSTDEC, $1); }
    | '(' type_name ')' '{' initializer_list '}'
        { $$ = ast_cast($2, ast_init_list($5)); }
    | '(' type_name ')' '{' initializer_list ',' '}'
        { $$ = ast_cast($2, ast_init_list($5)); }
    ;

argument_expression_list
    : assignment_expression
        { $$ = ast_list_single($1); }
    | argument_expression_list ',' assignment_expression
        { ast_list_append($1, $3); $$ = $1; }
    ;

primary_expression
    : IDENTIFIER
        { $$ = ast_name($1); free($1); }
    | constant
        { $$ = $1; }
    | string_literal
        { $$ = $1; }
    | '(' expression ')'
        { $$ = $2; }
    ;

string_literal
    : STRING_LITERAL
        { $$ = ast_string($1); free($1); }
    | string_literal STRING_LITERAL
        {
            /* Concatenate adjacent string literals (C99 6.4.5) */
            size_t len1 = strlen($1->data.str_val);
            size_t len2 = strlen($2);
            char *combined = malloc(len1 + len2 + 1);
            strcpy(combined, $1->data.str_val);
            strcat(combined, $2);
            free($1->data.str_val);
            $1->data.str_val = combined;
            free($2);
            $$ = $1;
        }
    ;

constant
    : INTEGER_CONSTANT
        { $$ = ast_int($1); }
    | FLOAT_CONSTANT
        { $$ = ast_float($1); }
    | CHAR_CONSTANT
        { $$ = ast_char($1); }
    ;

%%

void yyerror(const char *s) {
    fprintf(stderr, "Parse error at line %d: %s\n", lex_lineno, s);
}
