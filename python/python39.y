/*
 * python39.y - Portable POSIX yacc grammar for Python 3.9
 *
 * Adapted to LALR(1) from the official CPython 3.9 Grammar (PEP 526 type
 * annotations, PEP 570 positional-only `/`, PEP 572 walrus `:=`, PEP 614
 * relaxed decorators).
 *
 * Key LALR(1) techniques demonstrated for study:
 *   1. Stratified expression precedence (zero %left/%right needed).
 *   2. Non-recursive trailing-comma lists (`opt_comma`) that preserve
 *      1-element tuples `(1,)` vs. parenthesized `(1)` and reject `(1,,)`.
 *   3. Indentation tokens (`INDENT`, `DEDENT`, `NEWLINE`, `ENDMARKER`)
 *      produced by the lexer's beginning-of-line state machine.
 *
 * Conflicts: 0 shift/reduce, 0 reduce/reduce.
 */

%{
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include "ast.h"

extern int yylex(void);
extern int lex_lineno;
extern int lex_col;
extern const char *lex_filename;

void yyerror(const char *s);

AstNode *parsed_ast = NULL;
int parse_errors = 0;
%}

/* ========== Semantic Value Union ========== */

%union {
    unsigned long long uval;
    double dval;
    char *sval;
    AstNode *node;
    AstList *list;
    Operator op;
    int ival;
}

/* ========== Tokens ========== */

%token <sval> NAME
%token <sval> STRING
%token <uval> NUMBER
%token <dval> FLOAT_NUM
%token <dval> IMAG_NUM
%token NEWLINE INDENT DEDENT ENDMARKER LEX_ERROR

/* Keywords (Python 3.9 Reference 2.3.1) */
%token KW_FALSE KW_NONE KW_TRUE
%token KW_AND KW_AS KW_ASSERT KW_ASYNC KW_AWAIT KW_BREAK KW_CLASS
%token KW_CONTINUE KW_DEF KW_DEL KW_ELIF KW_ELSE KW_EXCEPT KW_FINALLY
%token KW_FOR KW_FROM KW_GLOBAL KW_IF KW_IMPORT KW_IN KW_IS KW_LAMBDA
%token KW_NONLOCAL KW_NOT KW_OR KW_PASS KW_RAISE KW_RETURN KW_TRY
%token KW_WHILE KW_WITH KW_YIELD

/* Compound operators & delimiters (Python 3.9 Reference 2.5-2.6) */
%token COLONEQUAL
%token PLUSEQ MINUSEQ STAREQ SLASHEQ PERCENTEQ AMPEQ BAREQ CARETEQ
%token LSHIFTEQ RSHIFTEQ STARSTAREQ SLASHSLASHEQ ATEQ
%token EQEQ NOTEQ LTEQ GTEQ LSHIFT RSHIFT STARSTAR SLASHSLASH
%token ELLIPSIS ARROW

%start file_input

/* ========== Non-terminal Types ========== */

%type <node> file_input statement simple_stmt compound_stmt small_stmt
%type <node> expr_stmt assignment_stmt augmented_assign_stmt annotated_stmt
%type <node> del_stmt pass_stmt break_stmt continue_stmt return_stmt
%type <node> raise_stmt global_stmt nonlocal_stmt assert_stmt
%type <node> import_stmt import_name import_from dotted_name
%type <node> dotted_as_name import_as_name
%type <node> if_stmt while_stmt for_stmt try_stmt with_stmt
%type <node> funcdef classdef decorated async_stmt suite except_clause
%type <node> with_item decorator
%type <node> named_expr_test expr or_expr and_expr not_expr comparison
%type <node> bitor_expr bitxor_expr bitand_expr shift_expr
%type <node> arith_expr term factor power await_expr
%type <node> atom atom_expr trailer lambda_expr strings
%type <node> subscript list_maker dictorsetmaker dict_items set_maker
%type <node> comp_for comp_if comp_iter yield_expr yield_arg
%type <node> star_expr test_or_star testlist_star_expr named_or_star
%type <node> testlist_named_expr del_target argument param lambda_param
%type <node> for_target for_targets_expr

%type <list> statements small_stmts assign_targets
%type <list> testlist_star_rest testlist_named_rest del_targets
%type <list> arglist arg_items trailer_list subscriptlist subscript_items
%type <list> parameters param_list lambda_params
%type <list> elif_list except_clauses with_items
%type <list> dotted_as_names import_as_names import_as_names_paren
%type <list> decorators for_targets_rest name_list

%type <op> comp_op augassign_op
%type <ival> dots

%%

/* =========================================================================
 * Module & Statements (Python 3.9 Reference 7, 8, 9)
 * ========================================================================= */

file_input
    : statements ENDMARKER
        { $$ = ast_module($1); parsed_ast = $$; }
    | ENDMARKER
        { $$ = ast_module(ast_list_new()); parsed_ast = $$; }
    ;

statements
    : statements statement
        { ast_list_append($1, $2); $$ = $1; }
    | statement
        { $$ = ast_list_single($1); }
    ;

statement
    : simple_stmt               { $$ = $1; }
    | compound_stmt             { $$ = $1; }
    ;

/* Optional trailing comma helper (used in non-recursive list endings) */
opt_comma
    : /* empty */
    | ','
    ;

/* =========================================================================
 * Simple Statements (Python 3.9 Reference 7)
 * ========================================================================= */

simple_stmt
    : small_stmts NEWLINE
        {
            if ($1->count == 1) {
                $$ = $1->items[0];
                free($1->items);
                free($1);
            } else {
                $$ = ast_stmtlist($1);
            }
        }
    | small_stmts ';' NEWLINE
        {
            if ($1->count == 1) {
                $$ = $1->items[0];
                free($1->items);
                free($1);
            } else {
                $$ = ast_stmtlist($1);
            }
        }
    ;

small_stmts
    : small_stmts ';' small_stmt
        { ast_list_append($1, $3); $$ = $1; }
    | small_stmt
        { $$ = ast_list_single($1); }
    ;

small_stmt
    : expr_stmt                 { $$ = $1; }
    | del_stmt                  { $$ = $1; }
    | pass_stmt                 { $$ = $1; }
    | break_stmt                { $$ = $1; }
    | continue_stmt             { $$ = $1; }
    | return_stmt               { $$ = $1; }
    | raise_stmt                { $$ = $1; }
    | import_stmt               { $$ = $1; }
    | global_stmt               { $$ = $1; }
    | nonlocal_stmt             { $$ = $1; }
    | assert_stmt               { $$ = $1; }
    ;

/* Expression, assignment, augmented assignment, and PEP 526 annotation */
expr_stmt
    : assignment_stmt           { $$ = $1; }
    | augmented_assign_stmt     { $$ = $1; }
    | annotated_stmt            { $$ = $1; }
    | testlist_star_expr        { $$ = ast_expr_stmt($1); }
    | yield_expr                { $$ = ast_expr_stmt($1); }
    ;

/* PEP 526: annotated variable declaration/assignment */
annotated_stmt
    : atom_expr ':' expr
        { $$ = ast_annassign($1, $3, NULL); }
    | atom_expr ':' expr '=' testlist_star_expr
        { $$ = ast_annassign($1, $3, $5); }
    | atom_expr ':' expr '=' yield_expr
        { $$ = ast_annassign($1, $3, $5); }
    ;

/* Chained assignment preserves each target separately */
assign_targets
    : testlist_star_expr '='
        { $$ = ast_list_single($1); }
    | assign_targets testlist_star_expr '='
        { ast_list_append($1, $2); $$ = $1; }
    ;

assignment_stmt
    : assign_targets testlist_star_expr
        { $$ = ast_assign($1, $2); }
    | assign_targets yield_expr
        { $$ = ast_assign($1, $2); }
    ;

augmented_assign_stmt
    : atom_expr augassign_op testlist_star_expr
        { $$ = ast_augassign($1, $2, $3); }
    | atom_expr augassign_op yield_expr
        { $$ = ast_augassign($1, $2, $3); }
    ;

augassign_op
    : PLUSEQ        { $$ = OP_ADD; }
    | MINUSEQ       { $$ = OP_SUB; }
    | STAREQ        { $$ = OP_MUL; }
    | SLASHEQ       { $$ = OP_DIV; }
    | PERCENTEQ     { $$ = OP_MOD; }
    | AMPEQ         { $$ = OP_BITAND; }
    | BAREQ         { $$ = OP_BITOR; }
    | CARETEQ       { $$ = OP_BITXOR; }
    | LSHIFTEQ      { $$ = OP_LSHIFT; }
    | RSHIFTEQ      { $$ = OP_RSHIFT; }
    | STARSTAREQ    { $$ = OP_POW; }
    | SLASHSLASHEQ  { $$ = OP_FLOORDIV; }
    | ATEQ          { $$ = OP_MATMUL; }
    ;

/* del statement (Python 3.9 Reference 7.5): targets only, no starred/binop */
del_stmt
    : KW_DEL del_targets opt_comma
        { $$ = ast_del($2); }
    ;

del_targets
    : del_target
        { $$ = ast_list_single($1); }
    | del_targets ',' del_target
        { ast_list_append($1, $3); $$ = $1; }
    ;

del_target
    : atom_expr
        { $$ = $1; }
    ;

pass_stmt
    : KW_PASS                   { $$ = ast_pass(); }
    ;

break_stmt
    : KW_BREAK                  { $$ = ast_break(); }
    ;

continue_stmt
    : KW_CONTINUE               { $$ = ast_continue(); }
    ;

return_stmt
    : KW_RETURN                 { $$ = ast_return(NULL); }
    | KW_RETURN testlist_star_expr
        { $$ = ast_return($2); }
    ;

raise_stmt
    : KW_RAISE                  { $$ = ast_raise(NULL, NULL); }
    | KW_RAISE expr             { $$ = ast_raise($2, NULL); }
    | KW_RAISE expr KW_FROM expr
        { $$ = ast_raise($2, $4); }
    ;

global_stmt
    : KW_GLOBAL name_list       { $$ = ast_global($2); }
    ;

nonlocal_stmt
    : KW_NONLOCAL name_list     { $$ = ast_nonlocal($2); }
    ;

name_list
    : name_list ',' NAME
        { ast_list_append($1, ast_name($3)); free($3); $$ = $1; }
    | NAME
        { $$ = ast_list_single(ast_name($1)); free($1); }
    ;

assert_stmt
    : KW_ASSERT expr            { $$ = ast_assert($2, NULL); }
    | KW_ASSERT expr ',' expr   { $$ = ast_assert($2, $4); }
    ;

/* Import statements (Python 3.9 Reference 7.11) */
import_stmt
    : import_name               { $$ = $1; }
    | import_from               { $$ = $1; }
    ;

import_name
    : KW_IMPORT dotted_as_names { $$ = ast_import($2); }
    ;

import_from
    : KW_FROM dotted_name KW_IMPORT '*'
        { $$ = ast_importfrom($2, NULL, 0); }
    | KW_FROM dotted_name KW_IMPORT '(' import_as_names_paren ')'
        { $$ = ast_importfrom($2, $5, 0); }
    | KW_FROM dotted_name KW_IMPORT import_as_names
        { $$ = ast_importfrom($2, $4, 0); }
    | KW_FROM dots dotted_name KW_IMPORT '*'
        { $$ = ast_importfrom($3, NULL, $2); }
    | KW_FROM dots dotted_name KW_IMPORT '(' import_as_names_paren ')'
        { $$ = ast_importfrom($3, $6, $2); }
    | KW_FROM dots dotted_name KW_IMPORT import_as_names
        { $$ = ast_importfrom($3, $5, $2); }
    | KW_FROM dots KW_IMPORT '*'
        { $$ = ast_importfrom(NULL, NULL, $2); }
    | KW_FROM dots KW_IMPORT '(' import_as_names_paren ')'
        { $$ = ast_importfrom(NULL, $5, $2); }
    | KW_FROM dots KW_IMPORT import_as_names
        { $$ = ast_importfrom(NULL, $4, $2); }
    ;

dots
    : dots '.'                  { $$ = $1 + 1; }
    | dots ELLIPSIS             { $$ = $1 + 3; }
    | '.'                       { $$ = 1; }
    | ELLIPSIS                  { $$ = 3; }
    ;

dotted_name
    : dotted_name '.' NAME
        { $$ = ast_attribute($1, $3); free($3); }
    | NAME
        { $$ = ast_name($1); free($1); }
    ;

dotted_as_names
    : dotted_as_names ',' dotted_as_name
        { ast_list_append($1, $3); $$ = $1; }
    | dotted_as_name
        { $$ = ast_list_single($1); }
    ;

dotted_as_name
    : dotted_name
        { $$ = ast_alias($1, NULL); }
    | dotted_name KW_AS NAME
        { $$ = ast_alias($1, $3); free($3); }
    ;

/* Unparenthesized `from m import a, b` forbids a trailing comma. */
import_as_names
    : import_as_names ',' import_as_name
        { ast_list_append($1, $3); $$ = $1; }
    | import_as_name
        { $$ = ast_list_single($1); }
    ;

import_as_names_paren
    : import_as_names opt_comma
        { $$ = $1; }
    ;

import_as_name
    : NAME
        { $$ = ast_alias(ast_name($1), NULL); free($1); }
    | NAME KW_AS NAME
        { $$ = ast_alias(ast_name($1), $3); free($1); free($3); }
    ;

/* =========================================================================
 * Compound Statements (Python 3.9 Reference 8)
 * ========================================================================= */

compound_stmt
    : if_stmt                   { $$ = $1; }
    | while_stmt                { $$ = $1; }
    | for_stmt                  { $$ = $1; }
    | try_stmt                  { $$ = $1; }
    | with_stmt                 { $$ = $1; }
    | funcdef                   { $$ = $1; }
    | classdef                  { $$ = $1; }
    | decorated                 { $$ = $1; }
    | async_stmt                { $$ = $1; }
    ;

if_stmt
    : KW_IF named_expr_test ':' suite elif_list KW_ELSE ':' suite
        { $$ = ast_if($2, $4, $5, $8); }
    | KW_IF named_expr_test ':' suite elif_list
        { $$ = ast_if($2, $4, $5, NULL); }
    | KW_IF named_expr_test ':' suite KW_ELSE ':' suite
        { $$ = ast_if($2, $4, NULL, $7); }
    | KW_IF named_expr_test ':' suite
        { $$ = ast_if($2, $4, NULL, NULL); }
    ;

elif_list
    : elif_list KW_ELIF named_expr_test ':' suite
        { ast_list_append($1, ast_elif($3, $5)); $$ = $1; }
    | KW_ELIF named_expr_test ':' suite
        { $$ = ast_list_single(ast_elif($2, $4)); }
    ;

while_stmt
    : KW_WHILE named_expr_test ':' suite KW_ELSE ':' suite
        { $$ = ast_while($2, $4, $7); }
    | KW_WHILE named_expr_test ':' suite
        { $$ = ast_while($2, $4, NULL); }
    ;

for_stmt
    : KW_FOR for_targets_expr KW_IN testlist_star_expr ':' suite
      KW_ELSE ':' suite
        { $$ = ast_for($2, $4, $6, $9); }
    | KW_FOR for_targets_expr KW_IN testlist_star_expr ':' suite
        { $$ = ast_for($2, $4, $6, NULL); }
    ;

for_targets_expr
    : for_target
        { $$ = $1; }
    | for_target ','
        { $$ = ast_tuple(ast_list_single($1)); }
    | for_target ',' for_targets_rest opt_comma
        { ast_list_prepend($3, $1); $$ = ast_tuple($3); }
    ;

for_targets_rest
    : for_target
        { $$ = ast_list_single($1); }
    | for_targets_rest ',' for_target
        { ast_list_append($1, $3); $$ = $1; }
    ;

for_target
    : atom_expr                 { $$ = $1; }
    | '*' for_target            { $$ = ast_starred($2); }
    ;

try_stmt
    : KW_TRY ':' suite except_clauses KW_ELSE ':' suite KW_FINALLY ':' suite
        { $$ = ast_try($3, $4, $7, $10); }
    | KW_TRY ':' suite except_clauses KW_FINALLY ':' suite
        { $$ = ast_try($3, $4, NULL, $7); }
    | KW_TRY ':' suite except_clauses KW_ELSE ':' suite
        { $$ = ast_try($3, $4, $7, NULL); }
    | KW_TRY ':' suite except_clauses
        { $$ = ast_try($3, $4, NULL, NULL); }
    | KW_TRY ':' suite KW_FINALLY ':' suite
        { $$ = ast_try($3, NULL, NULL, $6); }
    ;

except_clauses
    : except_clauses except_clause
        { ast_list_append($1, $2); $$ = $1; }
    | except_clause
        { $$ = ast_list_single($1); }
    ;

except_clause
    : KW_EXCEPT ':' suite
        { $$ = ast_except(NULL, NULL, $3); }
    | KW_EXCEPT expr ':' suite
        { $$ = ast_except($2, NULL, $4); }
    | KW_EXCEPT expr KW_AS NAME ':' suite
        { $$ = ast_except($2, $4, $6); free($4); }
    ;

with_stmt
    : KW_WITH with_items ':' suite
        { $$ = ast_with($2, $4); }
    ;

with_items
    : with_items ',' with_item
        { ast_list_append($1, $3); $$ = $1; }
    | with_item
        { $$ = ast_list_single($1); }
    ;

with_item
    : expr
        { $$ = ast_withitem($1, NULL); }
    | expr KW_AS expr
        { $$ = ast_withitem($1, $3); }
    ;

/* Function definitions with PEP 570 positional-only '/' (Reference 8.6) */
funcdef
    : KW_DEF NAME parameters ':' suite
        { $$ = ast_funcdef($2, $3, NULL, $5); free($2); }
    | KW_DEF NAME parameters ARROW expr ':' suite
        { $$ = ast_funcdef($2, $3, $5, $7); free($2); }
    ;

parameters
    : '(' ')'                   { $$ = ast_list_new(); }
    | '(' param_list opt_comma ')'
        { $$ = $2; }
    ;

param_list
    : param_list ',' param
        { ast_list_append($1, $3); $$ = $1; }
    | param
        { $$ = ast_list_single($1); }
    ;

param
    : NAME
        { $$ = ast_param($1, NULL, NULL); free($1); }
    | NAME ':' expr
        { $$ = ast_param($1, $3, NULL); free($1); }
    | NAME '=' expr
        { $$ = ast_param($1, NULL, $3); free($1); }
    | NAME ':' expr '=' expr
        { $$ = ast_param($1, $3, $5); free($1); }
    | '/'
        { $$ = ast_param_posonly(); }
    | '*'
        { $$ = ast_param_star("", NULL); }
    | '*' NAME
        { $$ = ast_param_star($2, NULL); free($2); }
    | '*' NAME ':' expr
        { $$ = ast_param_star($2, $4); free($2); }
    | STARSTAR NAME
        { $$ = ast_param_kwargs($2, NULL); free($2); }
    | STARSTAR NAME ':' expr
        { $$ = ast_param_kwargs($2, $4); free($2); }
    ;

classdef
    : KW_CLASS NAME ':' suite
        { $$ = ast_classdef($2, NULL, $4); free($2); }
    | KW_CLASS NAME '(' ')' ':' suite
        { $$ = ast_classdef($2, ast_list_new(), $6); free($2); }
    | KW_CLASS NAME '(' arglist ')' ':' suite
        { $$ = ast_classdef($2, $4, $7); free($2); }
    ;

/* Decorators (PEP 614): only def, class, and async def may be decorated. */
decorated
    : decorators funcdef
        { $$ = ast_decorated($1, $2); }
    | decorators classdef
        { $$ = ast_decorated($1, $2); }
    | decorators KW_ASYNC funcdef
        { $$ = ast_decorated($1, ast_async($3)); }
    ;

decorators
    : decorators decorator
        { ast_list_append($1, $2); $$ = $1; }
    | decorator
        { $$ = ast_list_single($1); }
    ;

decorator
    : '@' named_expr_test NEWLINE
        { $$ = $2; }
    ;

async_stmt
    : KW_ASYNC funcdef          { $$ = ast_async($2); }
    | KW_ASYNC for_stmt         { $$ = ast_async($2); }
    | KW_ASYNC with_stmt        { $$ = ast_async($2); }
    ;

suite
    : simple_stmt               { $$ = $1; }
    | NEWLINE INDENT statements DEDENT
        { $$ = ast_stmtlist($3); }
    ;

/* =========================================================================
 * Expressions (Python 3.9 Reference 6)
 * ========================================================================= */

/* PEP 572 walrus expression allowed in conditions, containers, and calls. */
named_expr_test
    : expr                      { $$ = $1; }
    | NAME COLONEQUAL expr
        { $$ = ast_namedexpr(ast_name($1), $3); free($1); }
    ;

expr
    : or_expr KW_IF or_expr KW_ELSE expr
        { $$ = ast_ifexp($3, $1, $5); }
    | or_expr                   { $$ = $1; }
    | lambda_expr               { $$ = $1; }
    ;

lambda_expr
    : KW_LAMBDA ':' expr
        { $$ = ast_lambda(ast_list_new(), $3); }
    | KW_LAMBDA lambda_params opt_comma ':' expr
        { $$ = ast_lambda($2, $5); }
    ;

lambda_params
    : lambda_params ',' lambda_param
        { ast_list_append($1, $3); $$ = $1; }
    | lambda_param
        { $$ = ast_list_single($1); }
    ;

lambda_param
    : NAME
        { $$ = ast_param($1, NULL, NULL); free($1); }
    | NAME '=' expr
        { $$ = ast_param($1, NULL, $3); free($1); }
    | '/'
        { $$ = ast_param_posonly(); }
    | '*'
        { $$ = ast_param_star("", NULL); }
    | '*' NAME
        { $$ = ast_param_star($2, NULL); free($2); }
    | STARSTAR NAME
        { $$ = ast_param_kwargs($2, NULL); free($2); }
    ;

or_expr
    : or_expr KW_OR and_expr    { $$ = ast_boolop(OP_OR, $1, $3); }
    | and_expr                  { $$ = $1; }
    ;

and_expr
    : and_expr KW_AND not_expr  { $$ = ast_boolop(OP_AND, $1, $3); }
    | not_expr                  { $$ = $1; }
    ;

not_expr
    : KW_NOT not_expr           { $$ = ast_unaryop(OP_NOT, $2); }
    | comparison                { $$ = $1; }
    ;

/* Flat chained comparisons (a < b < c -> COMPARE(<, <) [a, b, c]) */
comparison
    : comparison comp_op bitor_expr
        { $$ = ast_compare_append($1, $2, $3); }
    | bitor_expr
        { $$ = $1; }
    ;

comp_op
    : '<'                       { $$ = OP_LT; }
    | '>'                       { $$ = OP_GT; }
    | EQEQ                      { $$ = OP_EQ; }
    | GTEQ                      { $$ = OP_GE; }
    | LTEQ                      { $$ = OP_LE; }
    | NOTEQ                     { $$ = OP_NE; }
    | KW_IN                     { $$ = OP_IN; }
    | KW_NOT KW_IN              { $$ = OP_NOTIN; }
    | KW_IS                     { $$ = OP_IS; }
    | KW_IS KW_NOT              { $$ = OP_ISNOT; }
    ;

bitor_expr
    : bitor_expr '|' bitxor_expr
        { $$ = ast_binop(OP_BITOR, $1, $3); }
    | bitxor_expr               { $$ = $1; }
    ;

bitxor_expr
    : bitxor_expr '^' bitand_expr
        { $$ = ast_binop(OP_BITXOR, $1, $3); }
    | bitand_expr               { $$ = $1; }
    ;

bitand_expr
    : bitand_expr '&' shift_expr
        { $$ = ast_binop(OP_BITAND, $1, $3); }
    | shift_expr                { $$ = $1; }
    ;

shift_expr
    : shift_expr LSHIFT arith_expr
        { $$ = ast_binop(OP_LSHIFT, $1, $3); }
    | shift_expr RSHIFT arith_expr
        { $$ = ast_binop(OP_RSHIFT, $1, $3); }
    | arith_expr                { $$ = $1; }
    ;

arith_expr
    : arith_expr '+' term       { $$ = ast_binop(OP_ADD, $1, $3); }
    | arith_expr '-' term       { $$ = ast_binop(OP_SUB, $1, $3); }
    | term                      { $$ = $1; }
    ;

term
    : term '*' factor           { $$ = ast_binop(OP_MUL, $1, $3); }
    | term '@' factor           { $$ = ast_binop(OP_MATMUL, $1, $3); }
    | term '/' factor           { $$ = ast_binop(OP_DIV, $1, $3); }
    | term '%' factor           { $$ = ast_binop(OP_MOD, $1, $3); }
    | term SLASHSLASH factor    { $$ = ast_binop(OP_FLOORDIV, $1, $3); }
    | factor                    { $$ = $1; }
    ;

factor
    : '+' factor                { $$ = ast_unaryop(OP_UADD, $2); }
    | '-' factor                { $$ = ast_unaryop(OP_USUB, $2); }
    | '~' factor                { $$ = ast_unaryop(OP_INVERT, $2); }
    | power                     { $$ = $1; }
    ;

/* Right-associative exponentiation: -2**2 == -(2**2), 2**-3 == 2**(-3) */
power
    : await_expr STARSTAR factor
        { $$ = ast_binop(OP_POW, $1, $3); }
    | await_expr                { $$ = $1; }
    ;

await_expr
    : KW_AWAIT atom_expr        { $$ = ast_await($2); }
    | atom_expr                 { $$ = $1; }
    ;

atom_expr
    : atom trailer_list         { $$ = ast_apply_trailers($1, $2); }
    | atom                      { $$ = $1; }
    ;

trailer_list
    : trailer_list trailer      { ast_list_append($1, $2); $$ = $1; }
    | trailer                   { $$ = ast_list_single($1); }
    ;

trailer
    : '(' ')'                   { $$ = ast_trailer_call(ast_list_new()); }
    | '(' named_expr_test comp_for ')'
        { $$ = ast_trailer_call(ast_list_single(ast_genexp($2, $3))); }
    | '(' arglist ')'           { $$ = ast_trailer_call($2); }
    | '[' subscriptlist ']'     { $$ = ast_trailer_subscript($2); }
    | '.' NAME
        { $$ = ast_trailer_attr($2); free($2); }
    ;

atom
    : NAME                      { $$ = ast_name($1); free($1); }
    | NUMBER                    { $$ = ast_int($1); }
    | FLOAT_NUM                 { $$ = ast_float($1); }
    | IMAG_NUM                  { $$ = ast_complex($1); }
    | STRING                    { $$ = ast_string($1); free($1); }
    | strings                   { $$ = $1; }
    | KW_TRUE                   { $$ = ast_bool(1); }
    | KW_FALSE                  { $$ = ast_bool(0); }
    | KW_NONE                   { $$ = ast_none(); }
    | ELLIPSIS                  { $$ = ast_ellipsis(); }
    | '(' ')'                   { $$ = ast_tuple(ast_list_new()); }
    | '(' testlist_named_expr ')'
        { $$ = $2; }
    | '(' named_expr_test comp_for ')'
        { $$ = ast_genexp($2, $3); }
    | '(' yield_expr ')'        { $$ = $2; }
    | '[' ']'                   { $$ = ast_list(ast_list_new()); }
    | '[' list_maker ']'        { $$ = $2; }
    | '{' '}'
        { $$ = ast_dict(ast_list_new(), ast_list_new()); }
    | '{' dictorsetmaker '}'    { $$ = $2; }
    ;

strings
    : strings STRING
        { $$ = ast_strconcat($1, ast_string($2)); free($2); }
    | STRING STRING
        { $$ = ast_strconcat(ast_string($1), ast_string($2)); free($1); free($2); }
    ;

/* Subscripts & slices (Python 3.9 Reference 6.3.2-6.3.3) */
subscriptlist
    : subscript_items opt_comma { $$ = $1; }
    ;

subscript_items
    : subscript_items ',' subscript
        { ast_list_append($1, $3); $$ = $1; }
    | subscript
        { $$ = ast_list_single($1); }
    ;

subscript
    : expr                      { $$ = $1; }
    | expr ':' expr             { $$ = ast_slice($1, $3, NULL); }
    | expr ':' expr ':'         { $$ = ast_slice($1, $3, NULL); }
    | expr ':' expr ':' expr    { $$ = ast_slice($1, $3, $5); }
    | ':' expr                  { $$ = ast_slice(NULL, $2, NULL); }
    | ':' expr ':'              { $$ = ast_slice(NULL, $2, NULL); }
    | ':' expr ':' expr         { $$ = ast_slice(NULL, $2, $4); }
    | expr ':'                  { $$ = ast_slice($1, NULL, NULL); }
    | expr ':' ':'              { $$ = ast_slice($1, NULL, NULL); }
    | expr ':' ':' expr         { $$ = ast_slice($1, NULL, $4); }
    | ':'                       { $$ = ast_slice(NULL, NULL, NULL); }
    | ':' ':'                   { $$ = ast_slice(NULL, NULL, NULL); }
    | ':' ':' expr              { $$ = ast_slice(NULL, NULL, $3); }
    ;

/* List, dict, and set displays & comprehensions (Reference 6.2.4-6.2.7) */
list_maker
    : testlist_named_rest opt_comma
        { $$ = ast_list($1); }
    | named_expr_test comp_for
        { $$ = ast_listcomp($1, $2); }
    ;

dictorsetmaker
    : dict_items opt_comma      { $$ = $1; }
    | named_expr_test ':' named_expr_test comp_for
        { $$ = ast_dictcomp($1, $3, $4); }
    | set_maker                 { $$ = $1; }
    ;

dict_items
    : dict_items ',' named_expr_test ':' named_expr_test
        { $$ = ast_dict_add($1, $3, $5); }
    | named_expr_test ':' named_expr_test
        { $$ = ast_dict(ast_list_single($1), ast_list_single($3)); }
    | dict_items ',' STARSTAR expr
        { $$ = ast_dict_add($1, NULL, $4); }
    | STARSTAR expr
        { $$ = ast_dict(ast_list_single(NULL), ast_list_single($2)); }
    ;

set_maker
    : testlist_named_rest opt_comma
        { $$ = ast_set($1); }
    | named_expr_test comp_for
        { $$ = ast_setcomp($1, $2); }
    ;

comp_for
    : KW_FOR for_targets_expr KW_IN or_expr comp_iter
        { $$ = ast_comprehension($2, $4, $5, 0); }
    | KW_FOR for_targets_expr KW_IN or_expr
        { $$ = ast_comprehension($2, $4, NULL, 0); }
    | KW_ASYNC KW_FOR for_targets_expr KW_IN or_expr comp_iter
        { $$ = ast_comprehension($3, $5, $6, 1); }
    | KW_ASYNC KW_FOR for_targets_expr KW_IN or_expr
        { $$ = ast_comprehension($3, $5, NULL, 1); }
    ;

comp_iter
    : comp_for                  { $$ = $1; }
    | comp_if                   { $$ = $1; }
    ;

/*
 * Per CPython 3.9 Grammar (test_nocond), a comprehension `if` filter takes
 * `or_expr` (not unparenthesized ternary or walrus), avoiding ambiguity
 * with chained `if` filters (`[x for x in xs if a if b]`).
 */
comp_if
    : KW_IF or_expr comp_iter
        { $$ = ast_compif($2, $3); }
    | KW_IF or_expr
        { $$ = ast_compif($2, NULL); }
    ;

yield_expr
    : KW_YIELD yield_arg        { $$ = ast_yield($2); }
    | KW_YIELD                  { $$ = ast_yield(NULL); }
    ;

yield_arg
    : KW_FROM expr              { $$ = ast_yieldfrom($2); }
    | testlist_star_expr        { $$ = $1; }
    ;

star_expr
    : '*' expr                  { $$ = ast_starred($2); }
    ;

/* Call arguments (sole genexp handled in trailer rule) */
arglist
    : arg_items opt_comma       { $$ = $1; }
    ;

arg_items
    : arg_items ',' argument
        { ast_list_append($1, $3); $$ = $1; }
    | argument
        { $$ = ast_list_single($1); }
    ;

argument
    : named_expr_test           { $$ = $1; }
    | NAME '=' expr
        { $$ = ast_keyword($1, $3); free($1); }
    | '*' expr                  { $$ = ast_starred($2); }
    | STARSTAR expr             { $$ = ast_kwarg($2); }
    ;

/* Tuple-preserving expression lists without duplicate trailing commas */
test_or_star
    : expr                      { $$ = $1; }
    | star_expr                 { $$ = $1; }
    ;

testlist_star_expr
    : test_or_star
        { $$ = $1; }
    | test_or_star ','
        { $$ = ast_tuple(ast_list_single($1)); }
    | test_or_star ',' testlist_star_rest opt_comma
        { ast_list_prepend($3, $1); $$ = ast_tuple($3); }
    ;

testlist_star_rest
    : test_or_star
        { $$ = ast_list_single($1); }
    | testlist_star_rest ',' test_or_star
        { ast_list_append($1, $3); $$ = $1; }
    ;

named_or_star
    : named_expr_test           { $$ = $1; }
    | star_expr                 { $$ = $1; }
    ;

testlist_named_expr
    : named_or_star
        { $$ = $1; }
    | named_or_star ','
        { $$ = ast_tuple(ast_list_single($1)); }
    | named_or_star ',' testlist_named_rest opt_comma
        { ast_list_prepend($3, $1); $$ = ast_tuple($3); }
    ;

testlist_named_rest
    : named_or_star
        { $$ = ast_list_single($1); }
    | testlist_named_rest ',' named_or_star
        { ast_list_append($1, $3); $$ = $1; }
    ;

%%

void yyerror(const char *s) {
    parse_errors++;
    fprintf(stderr, "%s:%d:%d: error: %s\n",
            lex_filename ? lex_filename : "<stdin>",
            lex_lineno, lex_col, s);
}
