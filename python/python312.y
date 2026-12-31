/*
 * python312.y - Portable POSIX yacc grammar for Python 3.12
 *
 * Adapted to LALR(1) from the official CPython 3.12 Grammar:
 *   - PEP 526 type annotations, PEP 570 positional-only `/`,
 *     PEP 572 walrus `:=`, PEP 614 relaxed decorators
 *   - PEP 634 structural pattern matching (`match` / `case`, soft keywords)
 *   - Python 3.10 parenthesized context managers (`with (a as x, b as y):`)
 *   - PEP 646 variadic generics (`*expr` in subscripts)
 *   - PEP 654 exception groups (`except*`)
 *   - PEP 695 type parameter syntax (`type`, `def f[T]`, `class C[T]`)
 *   - PEP 701 formalized f-strings (`FSTRING_START`/`MIDDLE`/`END`)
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

/* Unpack Python 3.10+ `with (a, b):` tuple syntax into individual items. */
static AstNode *make_with_stmt(AstList *items, AstNode *body) {
    if (items && items->count == 1) {
        AstNode *only = items->items[0];
        if (only->kind == AST_WITHITEM && only->data.withitem.var == NULL &&
            only->data.withitem.context &&
            only->data.withitem.context->kind == AST_TUPLE) {
            AstList *elts = only->data.withitem.context->data.list.elts;
            AstList *unpacked = ast_list_new();
            for (int i = 0; i < elts->count; i++) {
                ast_list_append(unpacked, ast_withitem(elts->items[i], NULL));
            }
            return ast_with(unpacked, body);
        }
    }
    return ast_with(items, body);
}

static char check_fstring_conv(const char *name) {
    if (name && name[1] == '\0' &&
        (name[0] == 'r' || name[0] == 's' || name[0] == 'a')) {
        return name[0];
    }
    yyerror("invalid f-string conversion specifier");
    return 0;
}

static AstNode *make_capture_or_wildcard(const char *name) {
    if (name && strcmp(name, "_") == 0)
        return ast_match_as(NULL, NULL);
    return ast_match_as(NULL, name);
}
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
%token <sval> STRING FSTRING_MIDDLE
%token <uval> NUMBER
%token <dval> FLOAT_NUM
%token <dval> IMAG_NUM
%token NEWLINE INDENT DEDENT ENDMARKER LEX_ERROR
%token FSTRING_START FSTRING_END

/* Hard keywords (Python 3.12 Reference 2.3.1) */
%token KW_FALSE KW_NONE KW_TRUE
%token KW_AND KW_AS KW_ASSERT KW_ASYNC KW_AWAIT KW_BREAK KW_CLASS
%token KW_CONTINUE KW_DEF KW_DEL KW_ELIF KW_ELSE KW_EXCEPT KW_FINALLY
%token KW_FOR KW_FROM KW_GLOBAL KW_IF KW_IMPORT KW_IN KW_IS KW_LAMBDA
%token KW_NONLOCAL KW_NOT KW_OR KW_PASS KW_RAISE KW_RETURN KW_TRY
%token KW_WHILE KW_WITH KW_YIELD

/* Soft keywords classified by lexer lookahead (PEP 634, PEP 695) */
%token KW_MATCH KW_CASE KW_TYPE

/* Compound operators & delimiters (Python 3.12 Reference 2.5-2.6) */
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
%type <node> raise_stmt global_stmt nonlocal_stmt assert_stmt type_alias_stmt
%type <node> import_stmt import_name import_from dotted_name
%type <node> dotted_as_name import_as_name
%type <node> if_stmt while_stmt for_stmt try_stmt with_stmt match_stmt
%type <node> funcdef classdef decorated async_stmt suite
%type <node> except_clause except_star_clause with_item decorator
%type <node> type_param case_block pattern_guard
%type <node> named_expr_test expr or_expr and_expr not_expr comparison
%type <node> bitor_expr bitxor_expr bitand_expr shift_expr
%type <node> arith_expr term factor power await_expr
%type <node> atom atom_expr trailer lambda_expr
%type <node> string_part strings fstring fstring_middle fstring_field
%type <node> fstring_expr opt_fstring_spec
%type <node> subscript list_maker dictorsetmaker dict_items set_maker
%type <node> comp_for comp_if comp_iter yield_expr yield_arg
%type <node> star_expr test_or_star testlist_star_expr named_or_star
%type <node> testlist_named_expr del_target argument param lambda_param
%type <node> for_target for_targets_expr subject_expr
%type <node> patterns pattern or_pattern closed_pattern
%type <node> maybe_star_pattern star_pattern literal_expr pattern_real
%type <node> pattern_attr mapping_pattern mapping_key class_pattern
%type <node> mapping_kv keyword_pattern

%type <list> statements small_stmts assign_targets
%type <list> testlist_star_rest testlist_named_rest del_targets
%type <list> arglist arg_items trailer_list subscriptlist subscript_items
%type <list> parameters param_list lambda_params opt_type_params type_param_list
%type <list> elif_list except_clauses except_star_clauses
%type <list> with_items with_items_as
%type <list> dotted_as_names import_as_names import_as_names_paren
%type <list> decorators for_targets_rest name_list
%type <list> fstring_middles case_blocks or_pattern_list
%type <list> maybe_star_patterns mapping_items
%type <list> class_pos_patterns class_kw_patterns

%type <op> comp_op augassign_op
%type <ival> dots opt_fstring_eq opt_fstring_conv

%%

/* =========================================================================
 * Module & Statements (Python 3.12 Reference 7, 8, 9)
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

opt_comma
    : /* empty */
    | ','
    ;

/* =========================================================================
 * Simple Statements (Python 3.12 Reference 7)
 * ========================================================================= */

simple_stmt
    : small_stmts NEWLINE
        { $$ = ($1->count == 1) ? $1->items[0] : ast_stmtlist($1); }
    | small_stmts ';' NEWLINE
        { $$ = ($1->count == 1) ? $1->items[0] : ast_stmtlist($1); }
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
    | type_alias_stmt           { $$ = $1; }
    ;

/* PEP 695: type alias statement (`type Point[T] = tuple[T, T]`) */
type_alias_stmt
    : KW_TYPE NAME opt_type_params '=' expr
        { $$ = ast_typealias($2, $3, $5); }
    ;

opt_type_params
    : /* empty */
        { $$ = NULL; }
    | '[' type_param_list opt_comma ']'
        { $$ = $2; }
    ;

type_param_list
    : type_param_list ',' type_param
        { ast_list_append($1, $3); $$ = $1; }
    | type_param
        { $$ = ast_list_single($1); }
    ;

type_param
    : NAME
        { $$ = ast_typevar($1, NULL); }
    | NAME ':' expr
        { $$ = ast_typevar($1, $3); }
    | '*' NAME
        { $$ = ast_typevartuple($2); }
    | STARSTAR NAME
        { $$ = ast_paramspec($2); }
    ;

/* Expression, assignment, augmented assignment, and PEP 526 annotation */
expr_stmt
    : assignment_stmt           { $$ = $1; }
    | augmented_assign_stmt     { $$ = $1; }
    | annotated_stmt            { $$ = $1; }
    | testlist_star_expr        { $$ = ast_expr_stmt($1); }
    | yield_expr                { $$ = ast_expr_stmt($1); }
    ;

annotated_stmt
    : atom_expr ':' expr
        { $$ = ast_annassign($1, $3, NULL); }
    | atom_expr ':' expr '=' testlist_star_expr
        { $$ = ast_annassign($1, $3, $5); }
    | atom_expr ':' expr '=' yield_expr
        { $$ = ast_annassign($1, $3, $5); }
    ;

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
    : atom_expr                 { $$ = $1; }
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
        { ast_list_append($1, ast_name($3)); $$ = $1; }
    | NAME
        { $$ = ast_list_single(ast_name($1)); }
    ;

assert_stmt
    : KW_ASSERT expr            { $$ = ast_assert($2, NULL); }
    | KW_ASSERT expr ',' expr   { $$ = ast_assert($2, $4); }
    ;

/* Import statements (Python 3.12 Reference 7.11) */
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
        { $$ = ast_attribute($1, $3); }
    | NAME
        { $$ = ast_name($1); }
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
        { $$ = ast_alias($1, $3); }
    ;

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
        { $$ = ast_alias(ast_name($1), NULL); }
    | NAME KW_AS NAME
        { $$ = ast_alias(ast_name($1), $3); }
    ;

/* =========================================================================
 * Compound Statements (Python 3.12 Reference 8)
 * ========================================================================= */

compound_stmt
    : if_stmt                   { $$ = $1; }
    | while_stmt                { $$ = $1; }
    | for_stmt                  { $$ = $1; }
    | try_stmt                  { $$ = $1; }
    | with_stmt                 { $$ = $1; }
    | match_stmt                { $$ = $1; }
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

/* try / except / except* (PEP 654 forbids mixing except and except*) */
try_stmt
    : KW_TRY ':' suite except_clauses KW_ELSE ':' suite KW_FINALLY ':' suite
        { $$ = ast_try($3, $4, $7, $10); }
    | KW_TRY ':' suite except_clauses KW_FINALLY ':' suite
        { $$ = ast_try($3, $4, NULL, $7); }
    | KW_TRY ':' suite except_clauses KW_ELSE ':' suite
        { $$ = ast_try($3, $4, $7, NULL); }
    | KW_TRY ':' suite except_clauses
        { $$ = ast_try($3, $4, NULL, NULL); }
    | KW_TRY ':' suite except_star_clauses KW_ELSE ':' suite KW_FINALLY ':' suite
        { $$ = ast_try_star($3, $4, $7, $10); }
    | KW_TRY ':' suite except_star_clauses KW_FINALLY ':' suite
        { $$ = ast_try_star($3, $4, NULL, $7); }
    | KW_TRY ':' suite except_star_clauses KW_ELSE ':' suite
        { $$ = ast_try_star($3, $4, $7, NULL); }
    | KW_TRY ':' suite except_star_clauses
        { $$ = ast_try_star($3, $4, NULL, NULL); }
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
        { $$ = ast_except($2, $4, $6); }
    ;

except_star_clauses
    : except_star_clauses except_star_clause
        { ast_list_append($1, $2); $$ = $1; }
    | except_star_clause
        { $$ = ast_list_single($1); }
    ;

except_star_clause
    : KW_EXCEPT '*' expr ':' suite
        { $$ = ast_except($3, NULL, $5); }
    | KW_EXCEPT '*' expr KW_AS NAME ':' suite
        { $$ = ast_except($3, $5, $7); }
    ;

/*
 * Context managers (Python 3.10+ parenthesized `with (a as x, b as y,):`).
 * Parenthesized lists without `as` (`with (a, b):`) parse via `with_items`
 * and are unpacked in make_with_stmt(); lists containing at least one `as`
 * parse via `with_items_as` with zero LALR(1) conflicts.
 */
with_stmt
    : KW_WITH with_items ':' suite
        { $$ = make_with_stmt($2, $4); }
    | KW_WITH '(' with_items_as opt_comma ')' ':' suite
        { $$ = ast_with($3, $7); }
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

with_items_as
    : named_or_star KW_AS expr
        { $$ = ast_list_single(ast_withitem($1, $3)); }
    | named_or_star ',' named_or_star KW_AS expr
        {
            AstList *l = ast_list_single(ast_withitem($1, NULL));
            ast_list_append(l, ast_withitem($3, $5));
            $$ = l;
        }
    | named_or_star ',' testlist_named_rest ',' named_or_star KW_AS expr
        {
            AstList *l = ast_list_single(ast_withitem($1, NULL));
            for (int i = 0; i < $3->count; i++)
                ast_list_append(l, ast_withitem($3->items[i], NULL));
            ast_list_append(l, ast_withitem($5, $7));
            $$ = l;
        }
    | with_items_as ',' with_item
        { ast_list_append($1, $3); $$ = $1; }
    ;

/* =========================================================================
 * Structural Pattern Matching (PEP 634 / Python 3.10+)
 * ========================================================================= */

match_stmt
    : KW_MATCH subject_expr ':' NEWLINE INDENT case_blocks DEDENT
        { $$ = ast_match($2, $6); }
    ;

subject_expr
    : testlist_named_expr
        { $$ = $1; }
    ;

case_blocks
    : case_blocks case_block
        { ast_list_append($1, $2); $$ = $1; }
    | case_block
        { $$ = ast_list_single($1); }
    ;

case_block
    : KW_CASE patterns pattern_guard ':' suite
        { $$ = ast_match_case($2, $3, $5); }
    ;

pattern_guard
    : /* empty */
        { $$ = NULL; }
    | KW_IF named_expr_test
        { $$ = $2; }
    ;

patterns
    : pattern
        { $$ = $1; }
    | maybe_star_pattern ','
        { $$ = ast_match_sequence(ast_list_single($1)); }
    | maybe_star_pattern ',' maybe_star_patterns opt_comma
        { ast_list_prepend($3, $1); $$ = ast_match_sequence($3); }
    ;

pattern
    : or_pattern
        { $$ = $1; }
    | or_pattern KW_AS NAME
        { $$ = ast_match_as($1, $3); }
    ;

or_pattern
    : closed_pattern
        { $$ = $1; }
    | or_pattern_list
        { $$ = ast_match_or($1); }
    ;

or_pattern_list
    : closed_pattern '|' closed_pattern
        {
            AstList *l = ast_list_single($1);
            ast_list_append(l, $3);
            $$ = l;
        }
    | or_pattern_list '|' closed_pattern
        { ast_list_append($1, $3); $$ = $1; }
    ;

closed_pattern
    : literal_expr
        {
            if ($1->kind == AST_NONE || $1->kind == AST_BOOL)
                $$ = ast_match_singleton($1);
            else
                $$ = ast_match_value($1);
        }
    | NAME
        { $$ = make_capture_or_wildcard($1); }
    | pattern_attr
        { $$ = ast_match_value($1); }
    | '(' ')'
        { $$ = ast_match_sequence(ast_list_new()); }
    | '(' pattern ')'
        { $$ = $2; }
    | '(' maybe_star_pattern ',' ')'
        { $$ = ast_match_sequence(ast_list_single($2)); }
    | '(' maybe_star_pattern ',' maybe_star_patterns opt_comma ')'
        { ast_list_prepend($4, $2); $$ = ast_match_sequence($4); }
    | '[' ']'
        { $$ = ast_match_sequence(ast_list_new()); }
    | '[' maybe_star_patterns opt_comma ']'
        { $$ = ast_match_sequence($2); }
    | mapping_pattern
        { $$ = $1; }
    | class_pattern
        { $$ = $1; }
    ;

literal_expr
    : pattern_real
        { $$ = $1; }
    | IMAG_NUM
        { $$ = ast_complex($1); }
    | '-' IMAG_NUM
        { $$ = ast_unaryop(OP_USUB, ast_complex($2)); }
    | pattern_real '+' IMAG_NUM
        { $$ = ast_binop(OP_ADD, $1, ast_complex($3)); }
    | pattern_real '-' IMAG_NUM
        { $$ = ast_binop(OP_SUB, $1, ast_complex($3)); }
    | STRING
        { $$ = ast_string($1); }
    | strings
        { $$ = $1; }
    | KW_NONE
        { $$ = ast_none(); }
    | KW_TRUE
        { $$ = ast_bool(1); }
    | KW_FALSE
        { $$ = ast_bool(0); }
    ;

pattern_real
    : NUMBER
        { $$ = ast_int($1); }
    | FLOAT_NUM
        { $$ = ast_float($1); }
    | '-' NUMBER
        { $$ = ast_unaryop(OP_USUB, ast_int($2)); }
    | '-' FLOAT_NUM
        { $$ = ast_unaryop(OP_USUB, ast_float($2)); }
    ;

pattern_attr
    : NAME '.' NAME
        { $$ = ast_attribute(ast_name($1), $3); }
    | pattern_attr '.' NAME
        { $$ = ast_attribute($1, $3); }
    ;

maybe_star_patterns
    : maybe_star_patterns ',' maybe_star_pattern
        { ast_list_append($1, $3); $$ = $1; }
    | maybe_star_pattern
        { $$ = ast_list_single($1); }
    ;

maybe_star_pattern
    : star_pattern
        { $$ = $1; }
    | pattern
        { $$ = $1; }
    ;

star_pattern
    : '*' NAME
        { $$ = ast_match_star(strcmp($2, "_") == 0 ? NULL : $2); }
    ;

mapping_pattern
    : '{' '}'
        { $$ = ast_match_mapping(NULL, NULL, NULL); }
    | '{' STARSTAR NAME opt_comma '}'
        { $$ = ast_match_mapping(NULL, NULL, $3); }
    | '{' mapping_items opt_comma '}'
        {
            AstList *keys = ast_list_new();
            AstList *pats = ast_list_new();
            for (int i = 0; i < $2->count; i++) {
                AstNode *kv = $2->items[i];
                ast_list_append(keys, kv->data.namedexpr.target);
                ast_list_append(pats, kv->data.namedexpr.value);
            }
            $$ = ast_match_mapping(keys, pats, NULL);
        }
    | '{' mapping_items ',' STARSTAR NAME opt_comma '}'
        {
            AstList *keys = ast_list_new();
            AstList *pats = ast_list_new();
            for (int i = 0; i < $2->count; i++) {
                AstNode *kv = $2->items[i];
                ast_list_append(keys, kv->data.namedexpr.target);
                ast_list_append(pats, kv->data.namedexpr.value);
            }
            $$ = ast_match_mapping(keys, pats, $5);
        }
    ;

mapping_items
    : mapping_items ',' mapping_kv
        { ast_list_append($1, $3); $$ = $1; }
    | mapping_kv
        { $$ = ast_list_single($1); }
    ;

mapping_kv
    : mapping_key ':' pattern
        { $$ = ast_namedexpr($1, $3); }
    ;

mapping_key
    : literal_expr              { $$ = $1; }
    | pattern_attr              { $$ = $1; }
    ;

class_pattern
    : NAME '(' ')'
        { $$ = ast_match_class(ast_name($1), NULL, NULL, NULL); }
    | NAME '(' class_pos_patterns opt_comma ')'
        { $$ = ast_match_class(ast_name($1), $3, NULL, NULL); }
    | NAME '(' class_kw_patterns opt_comma ')'
        {
            AstList *attrs = ast_list_new();
            AstList *pats = ast_list_new();
            for (int i = 0; i < $3->count; i++) {
                AstNode *kw = $3->items[i];
                ast_list_append(attrs, ast_name(kw->data.keyword.arg));
                ast_list_append(pats, kw->data.keyword.value);
            }
            $$ = ast_match_class(ast_name($1), NULL, attrs, pats);
        }
    | NAME '(' class_pos_patterns ',' class_kw_patterns opt_comma ')'
        {
            AstList *attrs = ast_list_new();
            AstList *pats = ast_list_new();
            for (int i = 0; i < $5->count; i++) {
                AstNode *kw = $5->items[i];
                ast_list_append(attrs, ast_name(kw->data.keyword.arg));
                ast_list_append(pats, kw->data.keyword.value);
            }
            $$ = ast_match_class(ast_name($1), $3, attrs, pats);
        }
    | pattern_attr '(' ')'
        { $$ = ast_match_class($1, NULL, NULL, NULL); }
    | pattern_attr '(' class_pos_patterns opt_comma ')'
        { $$ = ast_match_class($1, $3, NULL, NULL); }
    | pattern_attr '(' class_kw_patterns opt_comma ')'
        {
            AstList *attrs = ast_list_new();
            AstList *pats = ast_list_new();
            for (int i = 0; i < $3->count; i++) {
                AstNode *kw = $3->items[i];
                ast_list_append(attrs, ast_name(kw->data.keyword.arg));
                ast_list_append(pats, kw->data.keyword.value);
            }
            $$ = ast_match_class($1, NULL, attrs, pats);
        }
    | pattern_attr '(' class_pos_patterns ',' class_kw_patterns opt_comma ')'
        {
            AstList *attrs = ast_list_new();
            AstList *pats = ast_list_new();
            for (int i = 0; i < $5->count; i++) {
                AstNode *kw = $5->items[i];
                ast_list_append(attrs, ast_name(kw->data.keyword.arg));
                ast_list_append(pats, kw->data.keyword.value);
            }
            $$ = ast_match_class($1, $3, attrs, pats);
        }
    ;

class_pos_patterns
    : class_pos_patterns ',' pattern
        { ast_list_append($1, $3); $$ = $1; }
    | pattern
        { $$ = ast_list_single($1); }
    ;

class_kw_patterns
    : class_kw_patterns ',' keyword_pattern
        { ast_list_append($1, $3); $$ = $1; }
    | keyword_pattern
        { $$ = ast_list_single($1); }
    ;

keyword_pattern
    : NAME '=' pattern
        { $$ = ast_keyword($1, $3); }
    ;

/* =========================================================================
 * Functions, Classes, Decorators, Async (Python 3.12 Reference 8.6-8.9)
 * ========================================================================= */

funcdef
    : KW_DEF NAME opt_type_params parameters ':' suite
        { $$ = ast_funcdef($2, $3, $4, NULL, $6); }
    | KW_DEF NAME opt_type_params parameters ARROW expr ':' suite
        { $$ = ast_funcdef($2, $3, $4, $6, $8); }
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
        { $$ = ast_param($1, NULL, NULL); }
    | NAME ':' expr
        { $$ = ast_param($1, $3, NULL); }
    | NAME '=' expr
        { $$ = ast_param($1, NULL, $3); }
    | NAME ':' expr '=' expr
        { $$ = ast_param($1, $3, $5); }
    | '/'
        { $$ = ast_param_posonly(); }
    | '*'
        { $$ = ast_param_star("", NULL); }
    | '*' NAME
        { $$ = ast_param_star($2, NULL); }
    | '*' NAME ':' expr
        { $$ = ast_param_star($2, $4); }
    | '*' NAME ':' '*' expr
        { $$ = ast_param_star($2, ast_starred($5)); }
    | STARSTAR NAME
        { $$ = ast_param_kwargs($2, NULL); }
    | STARSTAR NAME ':' expr
        { $$ = ast_param_kwargs($2, $4); }
    ;

classdef
    : KW_CLASS NAME opt_type_params ':' suite
        { $$ = ast_classdef($2, $3, NULL, $5); }
    | KW_CLASS NAME opt_type_params '(' ')' ':' suite
        { $$ = ast_classdef($2, $3, ast_list_new(), $7); }
    | KW_CLASS NAME opt_type_params '(' arglist ')' ':' suite
        { $$ = ast_classdef($2, $3, $5, $8); }
    ;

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
 * Expressions (Python 3.12 Reference 6)
 * ========================================================================= */

named_expr_test
    : expr                      { $$ = $1; }
    | NAME COLONEQUAL expr
        { $$ = ast_namedexpr(ast_name($1), $3); }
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
        { $$ = ast_param($1, NULL, NULL); }
    | NAME '=' expr
        { $$ = ast_param($1, NULL, $3); }
    | '/'
        { $$ = ast_param_posonly(); }
    | '*'
        { $$ = ast_param_star("", NULL); }
    | '*' NAME
        { $$ = ast_param_star($2, NULL); }
    | STARSTAR NAME
        { $$ = ast_param_kwargs($2, NULL); }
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
    | '.' NAME                  { $$ = ast_trailer_attr($2); }
    ;

atom
    : NAME                      { $$ = ast_name($1); }
    | NUMBER                    { $$ = ast_int($1); }
    | FLOAT_NUM                 { $$ = ast_float($1); }
    | IMAG_NUM                  { $$ = ast_complex($1); }
    | string_part               { $$ = $1; }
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

/* PEP 701: String and f-string literals with implicit concatenation */
string_part
    : STRING                    { $$ = ast_string($1); }
    | fstring                   { $$ = $1; }
    ;

strings
    : strings string_part
        { $$ = ast_strconcat($1, $2); }
    | string_part string_part
        { $$ = ast_strconcat($1, $2); }
    ;

fstring
    : FSTRING_START FSTRING_END
        { $$ = ast_joinedstr(ast_list_new()); }
    | FSTRING_START fstring_middles FSTRING_END
        { $$ = ast_joinedstr($2); }
    ;

fstring_middles
    : fstring_middles fstring_middle
        { ast_list_append($1, $2); $$ = $1; }
    | fstring_middle
        { $$ = ast_list_single($1); }
    ;

fstring_middle
    : FSTRING_MIDDLE            { $$ = ast_string($1); }
    | fstring_field             { $$ = $1; }
    ;

fstring_field
    : '{' fstring_expr opt_fstring_eq opt_fstring_conv opt_fstring_spec '}'
        { $$ = ast_formattedvalue($2, (char)$4, $3, $5); }
    ;

fstring_expr
    : testlist_named_expr       { $$ = $1; }
    | yield_expr                { $$ = $1; }
    ;

opt_fstring_eq
    : /* empty */               { $$ = 0; }
    | '='                       { $$ = 1; }
    ;

opt_fstring_conv
    : /* empty */               { $$ = 0; }
    | '!' NAME                  { $$ = check_fstring_conv($2); }
    ;

opt_fstring_spec
    : /* empty */               { $$ = NULL; }
    | ':'                       { $$ = ast_joinedstr(ast_list_new()); }
    | ':' fstring_middles       { $$ = ast_joinedstr($2); }
    ;

/* Subscripts, slices, and PEP 646 variadic starred subscripts */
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
    | '*' expr                  { $$ = ast_starred($2); }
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

/* List, dict, and set displays & comprehensions */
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
    | NAME '=' expr             { $$ = ast_keyword($1, $3); }
    | '*' expr                  { $$ = ast_starred($2); }
    | STARSTAR expr             { $$ = ast_kwarg($2); }
    ;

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
