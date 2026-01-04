/*
 * python39.y - POSIX yacc grammar for Python 3.9 syntax
 *
 * This grammar demonstrates POSIX yacc features including:
 * - %{ %} C code in declarations section
 * - %union for semantic value types
 * - %token with explicit token numbers
 * - %left, %right, %nonassoc for precedence
 * - %type <tag> for non-terminal types
 * - %start to specify start symbol
 * - %prec for contextual precedence override
 * - error token for error recovery
 * - yyerrok for error state reset
 *
 * Usage: yacc -d python39.y && lex python39.l && cc y.tab.c lex.yy.c -o parser
 */

%{
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include "ast.h"

extern int yylex(void);
extern int yylineno;

void yyerror(const char *s);

/* Global to hold the parsed AST */
AstNode *parsed_ast = NULL;
%}

/* ========== Semantic Value Union ========== */
%union {
    int ival;
    double dval;
    char *sval;
    AstNode *node;
    AstList *list;
    Operator op;
}

/* ========== Token Declarations ========== */
/* Pseudo-tokens for precedence */
%token UMINUS 257
%token <sval> NAME 258
%token <sval> STRING 259
%token <ival> NUMBER 260
%token <dval> FLOAT_NUM 261
%token NEWLINE 262
%token INDENT 263
%token DEDENT 264
%token ENDMARKER 265
%token UPLUS 266
%token UNOT 267

/* Keywords - explicit token numbers 300-334 */
%token KW_FALSE 300
%token KW_NONE 301
%token KW_TRUE 302
%token KW_AND 303
%token KW_AS 304
%token KW_ASSERT 305
%token KW_ASYNC 306
%token KW_AWAIT 307
%token KW_BREAK 308
%token KW_CLASS 309
%token KW_CONTINUE 310
%token KW_DEF 311
%token KW_DEL 312
%token KW_ELIF 313
%token KW_ELSE 314
%token KW_EXCEPT 315
%token KW_FINALLY 316
%token KW_FOR 317
%token KW_FROM 318
%token KW_GLOBAL 319
%token KW_IF 320
%token KW_IMPORT 321
%token KW_IN 322
%token KW_IS 323
%token KW_LAMBDA 324
%token KW_NONLOCAL 325
%token KW_NOT 326
%token KW_OR 327
%token KW_PASS 328
%token KW_RAISE 329
%token KW_RETURN 330
%token KW_TRY 331
%token KW_WHILE 332
%token KW_WITH 333
%token KW_YIELD 334

/* Compound operators - explicit token numbers 400-423 */
%token COLONEQUAL 400
%token PLUSEQ 401
%token MINUSEQ 402
%token STAREQ 403
%token SLASHEQ 404
%token PERCENTEQ 405
%token AMPEQ 406
%token BAREQ 407
%token CARETEQ 408
%token LSHIFTEQ 409
%token RSHIFTEQ 410
%token STARSTAREQ 411
%token SLASHSLASHEQ 412
%token ATEQ 413
%token EQEQ 414
%token NOTEQ 415
%token LTEQ 416
%token GTEQ 417
%token LSHIFT 418
%token RSHIFT 419
%token STARSTAR 420
%token SLASHSLASH 421
%token ELLIPSIS 422
%token ARROW 423

/* ========== Operator Precedence (lowest to highest) ========== */
/* Walrus operator */
%right COLONEQUAL

/* Boolean operators */
%left KW_OR
%left KW_AND
%right KW_NOT UNOT

/* Comparison operators - non-associative for chained comparisons */
%nonassoc KW_IN KW_IS NOTEQ EQEQ '<' '>' LTEQ GTEQ

/* Bitwise operators */
%left '|'
%left '^'
%left '&'
%left LSHIFT RSHIFT

/* Arithmetic operators */
%left '+' '-'
%left '*' '@' '/' '%' SLASHSLASH

/* Unary operators */
%right UMINUS UPLUS '~'

/* Exponentiation - right associative */
%right STARSTAR

/* ========== Start Symbol ========== */
%start file_input

/* ========== Non-terminal Types ========== */
%type <node> file_input statement simple_stmt compound_stmt
%type <node> expr_stmt assignment_stmt augmented_assign_stmt annotated_stmt
%type <node> if_stmt while_stmt for_stmt try_stmt with_stmt
%type <node> funcdef classdef decorated async_stmt
%type <node> expr or_expr and_expr not_expr comparison
%type <node> bitor_expr bitxor_expr bitand_expr shift_expr
%type <node> arith_expr term factor power await_expr primary
%type <node> atom atom_expr trailer
%type <node> argument
%type <node> comp_for comp_if comp_iter
%type <node> list_maker dict_maker set_maker
%type <node> param suite except_clause
%type <node> with_item
%type <node> import_stmt import_name import_from
%type <node> dotted_name dotted_as_name
%type <node> import_as_name
%type <node> decorator
%type <node> subscript
%type <node> dictorsetmaker star_expr
%type <node> yield_expr yield_arg
%type <node> lambda_expr
%type <node> named_expr target for_target
%type <node> del_stmt pass_stmt break_stmt continue_stmt return_stmt
%type <node> raise_stmt global_stmt nonlocal_stmt assert_stmt
%type <node> small_stmt
%type <node> strings

%type <list> statements small_stmts
%type <list> testlist exprlist arglist
%type <list> trailer_list
%type <list> parameters param_list lambda_params
%type <list> elif_list except_clauses
%type <list> with_items
%type <list> dotted_as_names
%type <list> import_as_names
%type <list> decorators
%type <list> sliceop subscriptlist
%type <list> rhs_list targets target_list for_targets
%type <list> name_list

%type <op> comp_op

%%

/* ========== File Structure ========== */
file_input
    : statements ENDMARKER         { $$ = ast_module($1); parsed_ast = $$; }
    | ENDMARKER                    { $$ = ast_module(ast_list_new()); parsed_ast = $$; }
    ;

statements
    : statements statement         { $$ = $1; ast_list_append($$, $2); }
    | statement                    { $$ = ast_list_single($1); }
    ;

statement
    : simple_stmt                  { $$ = $1; }
    | compound_stmt                { $$ = $1; }
    | error NEWLINE                { yyerrok; $$ = NULL; }
    ;

/* ========== Simple Statements ========== */
simple_stmt
    : small_stmts NEWLINE          { $$ = $1->count == 1 ? $1->items[0] : ast_stmtlist($1); }
    | small_stmts ';' NEWLINE      { $$ = $1->count == 1 ? $1->items[0] : ast_stmtlist($1); }
    ;

small_stmts
    : small_stmts ';' small_stmt   { $$ = $1; ast_list_append($$, $3); }
    | small_stmt                   { $$ = ast_list_single($1); }
    ;

small_stmt
    : expr_stmt                    { $$ = $1; }
    | del_stmt                     { $$ = $1; }
    | pass_stmt                    { $$ = $1; }
    | break_stmt                   { $$ = $1; }
    | continue_stmt                { $$ = $1; }
    | return_stmt                  { $$ = $1; }
    | raise_stmt                   { $$ = $1; }
    | import_stmt                  { $$ = $1; }
    | global_stmt                  { $$ = $1; }
    | nonlocal_stmt                { $$ = $1; }
    | assert_stmt                  { $$ = $1; }
    ;

/* ========== Expression Statement ========== */
expr_stmt
    : assignment_stmt              { $$ = $1; }
    | augmented_assign_stmt        { $$ = $1; }
    | annotated_stmt               { $$ = $1; }
    | named_expr                   { $$ = ast_expr_stmt($1); }
    | testlist                     { $$ = ast_expr_stmt(ast_list_to_expr($1)); }
    | yield_expr                   { $$ = ast_expr_stmt($1); }
    ;

/* Type annotation (PEP 526) */
annotated_stmt
    : NAME ':' expr                        { $$ = ast_annassign(ast_name($1), $3, NULL); }
    | NAME ':' expr '=' expr               { $$ = ast_annassign(ast_name($1), $3, $5); }
    | atom_expr ':' expr                   { $$ = ast_annassign($1, $3, NULL); }
    | atom_expr ':' expr '=' expr          { $$ = ast_annassign($1, $3, $5); }
    ;

assignment_stmt
    : testlist '=' rhs_list        { $$ = ast_assign(ast_list_to_expr($1), $3); }
    | testlist '=' yield_expr      { $$ = ast_assign(ast_list_to_expr($1), ast_list_single($3)); }
    ;

rhs_list
    : rhs_list '=' testlist        { $$ = $1; ast_list_append_list($$, $3); }
    | rhs_list '=' yield_expr      { $$ = $1; ast_list_append($$, $3); }
    | testlist                     { $$ = $1; }
    | yield_expr                   { $$ = ast_list_single($1); }
    ;

targets
    : targets '=' target           { $$ = $1; ast_list_append($$, $3); }
    | target                       { $$ = ast_list_single($1); }
    ;

target
    : atom_expr                    { $$ = $1; }
    | '(' target_list ')'          { $$ = ast_tuple($2); }
    | '(' target ')'               { $$ = $2; }
    /* Note: '[' target_list ']' removed to avoid conflict with list literals */
    ;

target_list
    : target_list ',' target       { $$ = $1; ast_list_append($$, $3); }
    | target                       { $$ = ast_list_single($1); }
    | target_list ','              { $$ = $1; }
    ;

augmented_assign_stmt
    : atom_expr PLUSEQ testlist         { $$ = ast_augassign($1, OP_ADD, ast_list_to_expr($3)); }
    | atom_expr MINUSEQ testlist        { $$ = ast_augassign($1, OP_SUB, ast_list_to_expr($3)); }
    | atom_expr STAREQ testlist         { $$ = ast_augassign($1, OP_MUL, ast_list_to_expr($3)); }
    | atom_expr SLASHEQ testlist        { $$ = ast_augassign($1, OP_DIV, ast_list_to_expr($3)); }
    | atom_expr PERCENTEQ testlist      { $$ = ast_augassign($1, OP_MOD, ast_list_to_expr($3)); }
    | atom_expr AMPEQ testlist          { $$ = ast_augassign($1, OP_BITAND, ast_list_to_expr($3)); }
    | atom_expr BAREQ testlist          { $$ = ast_augassign($1, OP_BITOR, ast_list_to_expr($3)); }
    | atom_expr CARETEQ testlist        { $$ = ast_augassign($1, OP_BITXOR, ast_list_to_expr($3)); }
    | atom_expr LSHIFTEQ testlist       { $$ = ast_augassign($1, OP_LSHIFT, ast_list_to_expr($3)); }
    | atom_expr RSHIFTEQ testlist       { $$ = ast_augassign($1, OP_RSHIFT, ast_list_to_expr($3)); }
    | atom_expr STARSTAREQ testlist     { $$ = ast_augassign($1, OP_POW, ast_list_to_expr($3)); }
    | atom_expr SLASHSLASHEQ testlist   { $$ = ast_augassign($1, OP_FLOORDIV, ast_list_to_expr($3)); }
    | atom_expr ATEQ testlist           { $$ = ast_augassign($1, OP_MATMUL, ast_list_to_expr($3)); }
    ;

/* Named expression (walrus operator) */
named_expr
    : NAME COLONEQUAL expr         { $$ = ast_namedexpr(ast_name($1), $3); }
    ;

/* ========== Other Simple Statements ========== */
del_stmt
    : KW_DEL exprlist              { $$ = ast_del($2); }
    ;

pass_stmt
    : KW_PASS                      { $$ = ast_pass(); }
    ;

break_stmt
    : KW_BREAK                     { $$ = ast_break(); }
    ;

continue_stmt
    : KW_CONTINUE                  { $$ = ast_continue(); }
    ;

return_stmt
    : KW_RETURN                    { $$ = ast_return(NULL); }
    | KW_RETURN testlist           { $$ = ast_return(ast_list_to_expr($2)); }
    ;

raise_stmt
    : KW_RAISE                     { $$ = ast_raise(NULL, NULL); }
    | KW_RAISE expr                { $$ = ast_raise($2, NULL); }
    | KW_RAISE expr KW_FROM expr   { $$ = ast_raise($2, $4); }
    ;

global_stmt
    : KW_GLOBAL name_list          { $$ = ast_global($2); }
    ;

nonlocal_stmt
    : KW_NONLOCAL name_list        { $$ = ast_nonlocal($2); }
    ;

name_list
    : name_list ',' NAME           { $$ = $1; ast_list_append($$, ast_name($3)); }
    | NAME                         { $$ = ast_list_single(ast_name($1)); }
    ;

assert_stmt
    : KW_ASSERT expr               { $$ = ast_assert($2, NULL); }
    | KW_ASSERT expr ',' expr      { $$ = ast_assert($2, $4); }
    ;

/* ========== Import Statements ========== */
import_stmt
    : import_name                  { $$ = $1; }
    | import_from                  { $$ = $1; }
    ;

import_name
    : KW_IMPORT dotted_as_names    { $$ = ast_import($2); }
    ;

import_from
    : KW_FROM dotted_name KW_IMPORT '*'                { $$ = ast_importfrom($2, NULL); }
    | KW_FROM dotted_name KW_IMPORT '(' import_as_names ')' { $$ = ast_importfrom($2, $5); }
    | KW_FROM dotted_name KW_IMPORT import_as_names    { $$ = ast_importfrom($2, $4); }
    | KW_FROM dots dotted_name KW_IMPORT '*'           { $$ = ast_importfrom($3, NULL); }
    | KW_FROM dots dotted_name KW_IMPORT '(' import_as_names ')' { $$ = ast_importfrom($3, $6); }
    | KW_FROM dots dotted_name KW_IMPORT import_as_names { $$ = ast_importfrom($3, $5); }
    | KW_FROM dots KW_IMPORT '*'                       { $$ = ast_importfrom(NULL, NULL); }
    | KW_FROM dots KW_IMPORT '(' import_as_names ')'   { $$ = ast_importfrom(NULL, $5); }
    | KW_FROM dots KW_IMPORT import_as_names           { $$ = ast_importfrom(NULL, $4); }
    ;

dots
    : dots '.'                     { }
    | '.'                          { }
    ;

dotted_name
    : dotted_name '.' NAME         { $$ = ast_attribute($1, $3); }
    | NAME                         { $$ = ast_name($1); }
    ;

dotted_as_names
    : dotted_as_names ',' dotted_as_name { $$ = $1; ast_list_append($$, $3); }
    | dotted_as_name               { $$ = ast_list_single($1); }
    ;

dotted_as_name
    : dotted_name                  { $$ = ast_alias($1, NULL); }
    | dotted_name KW_AS NAME       { $$ = ast_alias($1, $3); }
    ;

import_as_names
    : import_as_names ',' import_as_name { $$ = $1; ast_list_append($$, $3); }
    | import_as_name               { $$ = ast_list_single($1); }
    | import_as_names ','          { $$ = $1; }
    ;

import_as_name
    : NAME                         { $$ = ast_alias(ast_name($1), NULL); }
    | NAME KW_AS NAME              { $$ = ast_alias(ast_name($1), $3); }
    ;

/* ========== Compound Statements ========== */
compound_stmt
    : if_stmt                      { $$ = $1; }
    | while_stmt                   { $$ = $1; }
    | for_stmt                     { $$ = $1; }
    | try_stmt                     { $$ = $1; }
    | with_stmt                    { $$ = $1; }
    | funcdef                      { $$ = $1; }
    | classdef                     { $$ = $1; }
    | decorated                    { $$ = $1; }
    | async_stmt                   { $$ = $1; }
    ;

/* ========== If Statement ========== */
if_stmt
    : KW_IF expr ':' suite elif_list KW_ELSE ':' suite { $$ = ast_if($2, $4, $5, $8); }
    | KW_IF expr ':' suite elif_list                   { $$ = ast_if($2, $4, $5, NULL); }
    | KW_IF expr ':' suite KW_ELSE ':' suite           { $$ = ast_if($2, $4, NULL, $7); }
    | KW_IF expr ':' suite                             { $$ = ast_if($2, $4, NULL, NULL); }
    ;

elif_list
    : elif_list KW_ELIF expr ':' suite { $$ = $1; ast_list_append($$, ast_elif($3, $5)); }
    | KW_ELIF expr ':' suite       { $$ = ast_list_single(ast_elif($2, $4)); }
    ;

/* ========== While Statement ========== */
while_stmt
    : KW_WHILE expr ':' suite KW_ELSE ':' suite { $$ = ast_while($2, $4, $7); }
    | KW_WHILE expr ':' suite      { $$ = ast_while($2, $4, NULL); }
    ;

/* ========== For Statement ========== */
/* Uses for_targets instead of exprlist to avoid KW_IN conflict with comparisons */
for_stmt
    : KW_FOR for_targets KW_IN testlist ':' suite KW_ELSE ':' suite { $$ = ast_for(ast_list_to_expr($2), ast_list_to_expr($4), $6, $9); }
    | KW_FOR for_targets KW_IN testlist ':' suite                   { $$ = ast_for(ast_list_to_expr($2), ast_list_to_expr($4), $6, NULL); }
    ;

/* For loop targets - simpler than exprlist, avoids comparison conflict */
for_targets
    : for_targets ',' for_target   { $$ = $1; ast_list_append($$, $3); }
    | for_target                   { $$ = ast_list_single($1); }
    | for_targets ','              { $$ = $1; }
    ;

for_target
    : atom_expr                    { $$ = $1; }
    | '*' for_target               { $$ = ast_starred($2); }
    ;

/* ========== Try Statement ========== */
try_stmt
    : KW_TRY ':' suite except_clauses KW_ELSE ':' suite KW_FINALLY ':' suite { $$ = ast_try($3, $4, $7, $10); }
    | KW_TRY ':' suite except_clauses KW_FINALLY ':' suite                   { $$ = ast_try($3, $4, NULL, $7); }
    | KW_TRY ':' suite except_clauses KW_ELSE ':' suite                      { $$ = ast_try($3, $4, $7, NULL); }
    | KW_TRY ':' suite except_clauses                                         { $$ = ast_try($3, $4, NULL, NULL); }
    | KW_TRY ':' suite KW_FINALLY ':' suite                                   { $$ = ast_try($3, NULL, NULL, $6); }
    ;

except_clauses
    : except_clauses except_clause { $$ = $1; ast_list_append($$, $2); }
    | except_clause                { $$ = ast_list_single($1); }
    ;

except_clause
    : KW_EXCEPT ':' suite                    { $$ = ast_except(NULL, NULL, $3); }
    | KW_EXCEPT expr ':' suite               { $$ = ast_except($2, NULL, $4); }
    | KW_EXCEPT expr KW_AS NAME ':' suite    { $$ = ast_except($2, $4, $6); }
    ;

/* ========== With Statement ========== */
with_stmt
    : KW_WITH with_items ':' suite { $$ = ast_with($2, $4); }
    ;

with_items
    : with_items ',' with_item     { $$ = $1; ast_list_append($$, $3); }
    | with_item                    { $$ = ast_list_single($1); }
    ;

with_item
    : expr                         { $$ = ast_withitem($1, NULL); }
    | expr KW_AS target            { $$ = ast_withitem($1, $3); }
    ;

/* ========== Function Definition ========== */
funcdef
    : KW_DEF NAME parameters ':' suite                    { $$ = ast_funcdef($2, $3, NULL, $5); }
    | KW_DEF NAME parameters ARROW expr ':' suite         { $$ = ast_funcdef($2, $3, $5, $7); }
    ;

parameters
    : '(' ')'                      { $$ = ast_list_new(); }
    | '(' param_list ')'           { $$ = $2; }
    | '(' param_list ',' ')'       { $$ = $2; }
    ;

param_list
    : param_list ',' param         { $$ = $1; ast_list_append($$, $3); }
    | param                        { $$ = ast_list_single($1); }
    ;

param
    : NAME                         { $$ = ast_param($1, NULL, NULL); }
    | NAME ':' expr                { $$ = ast_param($1, $3, NULL); }
    | NAME '=' expr                { $$ = ast_param($1, NULL, $3); }
    | NAME ':' expr '=' expr       { $$ = ast_param($1, $3, $5); }
    | '*'                          { $$ = ast_param("*", NULL, NULL); }
    | '*' NAME                     { $$ = ast_param_star($2, NULL); }
    | '*' NAME ':' expr            { $$ = ast_param_star($2, $4); }
    | STARSTAR NAME                { $$ = ast_param_kwargs($2, NULL); }
    | STARSTAR NAME ':' expr       { $$ = ast_param_kwargs($2, $4); }
    ;

/* ========== Class Definition ========== */
classdef
    : KW_CLASS NAME ':' suite                       { $$ = ast_classdef($2, NULL, $4); }
    | KW_CLASS NAME '(' ')' ':' suite               { $$ = ast_classdef($2, ast_list_new(), $6); }
    | KW_CLASS NAME '(' arglist ')' ':' suite       { $$ = ast_classdef($2, $4, $7); }
    ;

/* ========== Decorators ========== */
decorated
    : decorators funcdef           { $$ = ast_decorated($1, $2); }
    | decorators classdef          { $$ = ast_decorated($1, $2); }
    | decorators async_stmt        { $$ = ast_decorated($1, $2); }
    ;

decorators
    : decorators decorator         { $$ = $1; ast_list_append($$, $2); }
    | decorator                    { $$ = ast_list_single($1); }
    ;

decorator
    : '@' expr NEWLINE                          { $$ = $2; }
    ;

/* ========== Async Statement ========== */
async_stmt
    : KW_ASYNC funcdef             { $$ = ast_async($2); }
    | KW_ASYNC for_stmt            { $$ = ast_async($2); }
    | KW_ASYNC with_stmt           { $$ = ast_async($2); }
    ;

/* ========== Suite (Block) ========== */
suite
    : simple_stmt                  { $$ = $1; }
    | NEWLINE INDENT statements DEDENT { $$ = ast_stmtlist($3); }
    ;

/* ========== Expressions ========== */
expr
    : or_expr KW_IF or_expr KW_ELSE expr  { $$ = ast_ifexp($3, $1, $5); }
    | or_expr                      { $$ = $1; }
    | lambda_expr                  { $$ = $1; }
    ;

lambda_expr
    : KW_LAMBDA ':' expr           { $$ = ast_lambda(ast_list_new(), $3); }
    | KW_LAMBDA lambda_params ':' expr { $$ = ast_lambda($2, $4); }
    ;

lambda_params
    : lambda_params ',' NAME       { $$ = $1; ast_list_append($$, ast_param($3, NULL, NULL)); }
    | NAME                         { $$ = ast_list_single(ast_param($1, NULL, NULL)); }
    | lambda_params ',' NAME '=' expr { $$ = $1; ast_list_append($$, ast_param($3, NULL, $5)); }
    | NAME '=' expr                { $$ = ast_list_single(ast_param($1, NULL, $3)); }
    | lambda_params ',' '*' NAME   { $$ = $1; ast_list_append($$, ast_param_star($4, NULL)); }
    | '*' NAME                     { $$ = ast_list_single(ast_param_star($2, NULL)); }
    | lambda_params ',' STARSTAR NAME { $$ = $1; ast_list_append($$, ast_param_kwargs($4, NULL)); }
    | STARSTAR NAME                { $$ = ast_list_single(ast_param_kwargs($2, NULL)); }
    ;

or_expr
    : or_expr KW_OR and_expr       { $$ = ast_boolop(OP_OR, $1, $3); }
    | and_expr                     { $$ = $1; }
    ;

and_expr
    : and_expr KW_AND not_expr     { $$ = ast_boolop(OP_AND, $1, $3); }
    | not_expr                     { $$ = $1; }
    ;

not_expr
    : KW_NOT not_expr %prec UNOT   { $$ = ast_unaryop(OP_NOT, $2); }
    | comparison                   { $$ = $1; }
    ;

/* Comparison - allows chaining like a < b < c */
comparison
    : comparison comp_op bitor_expr { $$ = ast_compare($1, $2, $3); }
    | bitor_expr                   { $$ = $1; }
    ;

comp_op
    : '<'                          { $$ = OP_LT; }
    | '>'                          { $$ = OP_GT; }
    | EQEQ                         { $$ = OP_EQ; }
    | GTEQ                         { $$ = OP_GE; }
    | LTEQ                         { $$ = OP_LE; }
    | NOTEQ                        { $$ = OP_NE; }
    | KW_IN                        { $$ = OP_IN; }
    | KW_NOT KW_IN                 { $$ = OP_NOTIN; }
    | KW_IS                        { $$ = OP_IS; }
    | KW_IS KW_NOT                 { $$ = OP_ISNOT; }
    ;

bitor_expr
    : bitor_expr '|' bitxor_expr   { $$ = ast_binop(OP_BITOR, $1, $3); }
    | bitxor_expr                  { $$ = $1; }
    ;

bitxor_expr
    : bitxor_expr '^' bitand_expr  { $$ = ast_binop(OP_BITXOR, $1, $3); }
    | bitand_expr                  { $$ = $1; }
    ;

bitand_expr
    : bitand_expr '&' shift_expr   { $$ = ast_binop(OP_BITAND, $1, $3); }
    | shift_expr                   { $$ = $1; }
    ;

shift_expr
    : shift_expr LSHIFT arith_expr { $$ = ast_binop(OP_LSHIFT, $1, $3); }
    | shift_expr RSHIFT arith_expr { $$ = ast_binop(OP_RSHIFT, $1, $3); }
    | arith_expr                   { $$ = $1; }
    ;

arith_expr
    : arith_expr '+' term          { $$ = ast_binop(OP_ADD, $1, $3); }
    | arith_expr '-' term          { $$ = ast_binop(OP_SUB, $1, $3); }
    | term                         { $$ = $1; }
    ;

term
    : term '*' factor              { $$ = ast_binop(OP_MUL, $1, $3); }
    | term '@' factor              { $$ = ast_binop(OP_MATMUL, $1, $3); }
    | term '/' factor              { $$ = ast_binop(OP_DIV, $1, $3); }
    | term '%' factor              { $$ = ast_binop(OP_MOD, $1, $3); }
    | term SLASHSLASH factor       { $$ = ast_binop(OP_FLOORDIV, $1, $3); }
    | factor                       { $$ = $1; }
    ;

factor
    : '+' factor %prec UPLUS       { $$ = ast_unaryop(OP_UADD, $2); }
    | '-' factor %prec UMINUS      { $$ = ast_unaryop(OP_USUB, $2); }
    | '~' factor                   { $$ = ast_unaryop(OP_INVERT, $2); }
    | power                        { $$ = $1; }
    ;

power
    : await_expr STARSTAR factor   { $$ = ast_binop(OP_POW, $1, $3); }
    | await_expr                   { $$ = $1; }
    ;

await_expr
    : KW_AWAIT primary             { $$ = ast_await($2); }
    | primary                      { $$ = $1; }
    ;

primary
    : atom_expr                    { $$ = $1; }
    ;

atom_expr
    : atom trailer_list            { $$ = ast_apply_trailers($1, $2); }
    | atom                         { $$ = $1; }
    ;

trailer_list
    : trailer_list trailer         { $$ = $1; ast_list_append($$, $2); }
    | trailer                      { $$ = ast_list_single($1); }
    ;

trailer
    : '(' ')'                      { $$ = ast_trailer_call(ast_list_new()); }
    | '(' arglist ')'              { $$ = ast_trailer_call($2); }
    | '[' subscriptlist ']'        { $$ = ast_trailer_subscript($2); }
    | '.' NAME                     { $$ = ast_trailer_attr($2); }
    ;

/* ========== Atoms ========== */
atom
    : NAME                         { $$ = ast_name($1); }
    | NUMBER                       { $$ = ast_int($1); }
    | FLOAT_NUM                    { $$ = ast_float($1); }
    | STRING                       { $$ = ast_string($1); }
    | strings                      { $$ = $1; }
    | KW_TRUE                      { $$ = ast_bool(1); }
    | KW_FALSE                     { $$ = ast_bool(0); }
    | KW_NONE                      { $$ = ast_none(); }
    | ELLIPSIS                     { $$ = ast_ellipsis(); }
    | '(' ')'                      { $$ = ast_tuple(ast_list_new()); }
    | '(' testlist ')'             { $$ = ast_list_to_expr($2); }
    | '(' named_expr ')'           { $$ = $2; }
    | '(' expr comp_for ')'        { $$ = ast_genexp($2, $3); }
    | '(' yield_expr ')'           { $$ = $2; }
    | '[' ']'                      { $$ = ast_list(ast_list_new()); }
    | '[' list_maker ']'           { $$ = $2; }
    | '{' '}'                      { $$ = ast_dict(ast_list_new(), ast_list_new()); }
    | '{' dictorsetmaker '}'       { $$ = $2; }
    ;

/* Multiple consecutive strings are concatenated */
strings
    : strings STRING               { $$ = ast_strconcat($1, ast_string($2)); }
    | STRING STRING                { $$ = ast_strconcat(ast_string($1), ast_string($2)); }
    ;

/* ========== Subscript ========== */
subscriptlist
    : subscriptlist ',' subscript  { $$ = $1; ast_list_append($$, $3); }
    | subscript                    { $$ = ast_list_single($1); }
    | subscriptlist ','            { $$ = $1; }
    ;

subscript
    : expr                         { $$ = $1; }
    | expr ':' expr                { $$ = ast_slice($1, $3, NULL); }
    | expr ':' expr ':' expr       { $$ = ast_slice($1, $3, $5); }
    | ':' expr                     { $$ = ast_slice(NULL, $2, NULL); }
    | ':' expr ':' expr            { $$ = ast_slice(NULL, $2, $4); }
    | expr ':'                     { $$ = ast_slice($1, NULL, NULL); }
    | expr ':' ':' expr            { $$ = ast_slice($1, NULL, $4); }
    | ':'                          { $$ = ast_slice(NULL, NULL, NULL); }
    | ':' ':'                      { $$ = ast_slice(NULL, NULL, NULL); }
    | ':' ':' expr                 { $$ = ast_slice(NULL, NULL, $3); }
    ;

sliceop
    : ':' expr                     { $$ = ast_list_single($2); }
    | ':'                          { $$ = ast_list_single(NULL); }
    ;

/* ========== List, Dict, Set Makers ========== */
list_maker
    : testlist                     { $$ = ast_list($1); }
    | expr comp_for                { $$ = ast_listcomp($1, $2); }
    ;

dictorsetmaker
    : dict_maker                   { $$ = $1; }
    | set_maker                    { $$ = $1; }
    ;

dict_maker
    : dict_maker ',' expr ':' expr { $$ = ast_dict_add($1, $3, $5); }
    | expr ':' expr                { $$ = ast_dict(ast_list_single($1), ast_list_single($3)); }
    | dict_maker ','               { $$ = $1; }
    | expr ':' expr comp_for       { $$ = ast_dictcomp($1, $3, $4); }
    | dict_maker ',' STARSTAR expr { $$ = ast_dict_add($1, NULL, $4); }
    | STARSTAR expr                { $$ = ast_dict(ast_list_single(NULL), ast_list_single($2)); }
    ;

set_maker
    : testlist                     { $$ = ast_set($1); }
    | expr comp_for                { $$ = ast_setcomp($1, $2); }
    ;

/* ========== Comprehensions ========== */
/* Uses for_targets instead of exprlist to avoid KW_IN conflict */
comp_for
    : KW_FOR for_targets KW_IN or_expr comp_iter { $$ = ast_comprehension(ast_list_to_expr($2), $4, $5, 0); }
    | KW_FOR for_targets KW_IN or_expr           { $$ = ast_comprehension(ast_list_to_expr($2), $4, NULL, 0); }
    | KW_ASYNC KW_FOR for_targets KW_IN or_expr comp_iter { $$ = ast_comprehension(ast_list_to_expr($3), $5, $6, 1); }
    | KW_ASYNC KW_FOR for_targets KW_IN or_expr  { $$ = ast_comprehension(ast_list_to_expr($3), $5, NULL, 1); }
    ;

comp_iter
    : comp_for                     { $$ = $1; }
    | comp_if                      { $$ = $1; }
    ;

comp_if
    : KW_IF or_expr comp_iter      { $$ = ast_compif($2, $3); }
    | KW_IF or_expr                { $$ = ast_compif($2, NULL); }
    ;

/* ========== Yield Expression ========== */
yield_expr
    : KW_YIELD yield_arg           { $$ = ast_yield($2); }
    | KW_YIELD                     { $$ = ast_yield(NULL); }
    ;

yield_arg
    : KW_FROM expr                 { $$ = ast_yieldfrom($2); }
    | testlist                     { $$ = ast_list_to_expr($1); }
    ;

/* ========== Star Expression ========== */
star_expr
    : '*' expr                     { $$ = ast_starred($2); }
    ;

/* ========== Argument Lists ========== */
arglist
    : arglist ',' argument         { $$ = $1; ast_list_append($$, $3); }
    | argument                     { $$ = ast_list_single($1); }
    | arglist ','                  { $$ = $1; }
    ;

argument
    : expr                         { $$ = $1; }
    | expr comp_for                { $$ = ast_genexp($1, $2); }
    | NAME '=' expr                { $$ = ast_keyword($1, $3); }
    | '*' expr                     { $$ = ast_starred($2); }
    | STARSTAR expr                { $$ = ast_kwarg($2); }
    ;

/* ========== Test and Expr Lists ========== */
testlist
    : testlist ',' expr            { $$ = $1; ast_list_append($$, $3); }
    | expr                         { $$ = ast_list_single($1); }
    | testlist ','                 { $$ = $1; }
    | testlist ',' star_expr       { $$ = $1; ast_list_append($$, $3); }
    | star_expr                    { $$ = ast_list_single($1); }
    ;

exprlist
    : exprlist ',' expr            { $$ = $1; ast_list_append($$, $3); }
    | expr                         { $$ = ast_list_single($1); }
    | exprlist ','                 { $$ = $1; }
    | exprlist ',' star_expr       { $$ = $1; ast_list_append($$, $3); }
    | star_expr                    { $$ = ast_list_single($1); }
    ;

%%

/* ========== Error Handler ========== */
void yyerror(const char *s) {
    fprintf(stderr, "Parse error at line %d: %s\n", yylineno, s);
}
