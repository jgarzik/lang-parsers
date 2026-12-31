/*
 * es51.y - Portable POSIX yacc grammar for ECMAScript 5.1 (ECMA-262 5.1)
 *
 * Follows ECMA-262 5.1 Annex A with classical LALR(1) encodings for:
 *   1. ExpressionStatement lookahead restriction (ES5.1 12.4):
 *      `expr_no_bf` forbids leading `{` and `function` so `block`,
 *      `object_literal`, `function_declaration`, and `function_expression`
 *      disambiguate with zero conflicts.
 *   2. ExpressionNoIn (ES5.1 11.14 / 12.6.3):
 *      Stratified `*_no_in` rules disambiguate `for (x in obj)` from
 *      `for (i = 0; ...)`.
 *   3. Canonical dangling-else resolution (ES5.1 12.5):
 *      Sole precedence directive `%nonassoc LOWER_THAN_ELSE / TOK_ELSE`.
 *   4. Automatic Semicolon Insertion & RegExp/Div lexical goals (ES5.1 7, 7.9):
 *      Handled cooperatively with `js_shim.c` and `js.l`.
 *
 * Conflicts: 0 shift/reduce, 0 reduce/reduce.
 */

%{
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include "ast.h"

int yylex(void);
void yyerror(const char *msg);
extern int lex_lineno;
extern int lex_col;
extern const char *lex_filename;

void set_goal_regexp(void);

AstNode *parse_result = NULL;
int parse_errors = 0;

static AstNode *append_seq(AstNode *left, AstNode *right) {
    if (left->kind == AST_SEQ) {
        ast_list_append(left->data.seq.exprs, right);
        return left;
    }
    AstList *list = ast_list_new();
    ast_list_append(list, left);
    ast_list_append(list, right);
    return ast_seq(list);
}
%}

/* ========== Semantic Value Union ========== */

%union {
    long long ival;
    double dval;
    char *sval;
    struct { char *pattern; char *flags; } regexp;
    AstNode *node;
    AstList *list;
    int op;
}

/* ========== Tokens (ECMA-262 5.1 section 7) ========== */

%token <dval> TOK_NUM
%token <sval> TOK_STR TOK_IDENT
%token <regexp> TOK_REGEXP
%token <ival> TOK_TRUE TOK_FALSE
%token TOK_NULL TOK_THIS TOK_LEX_ERROR

/* Keywords (ES5.1 7.6.1.1) */
%token TOK_BREAK TOK_CASE TOK_CATCH TOK_CONTINUE TOK_DEBUGGER TOK_DEFAULT
%token TOK_DELETE TOK_DO TOK_ELSE TOK_FINALLY TOK_FOR TOK_FUNCTION TOK_IF
%token TOK_IN TOK_INSTANCEOF TOK_NEW TOK_RETURN TOK_SWITCH TOK_THROW
%token TOK_TRY TOK_TYPEOF TOK_VAR TOK_VOID TOK_WHILE TOK_WITH

/* Future reserved words (ES5.1 7.6.1.2) */
%token TOK_CLASS TOK_CONST TOK_ENUM TOK_EXPORT TOK_EXTENDS TOK_IMPORT
%token TOK_SUPER

/* Multi-character punctuators (ES5.1 7.7) */
%token TOK_EQEQ TOK_NEQ TOK_EQEQEQ TOK_NEQEQ
%token TOK_LE TOK_GE TOK_ANDAND TOK_OROR
%token TOK_SHL TOK_SHR TOK_USHR
%token TOK_INC TOK_DEC
%token TOK_ADD_ASSIGN TOK_SUB_ASSIGN TOK_MUL_ASSIGN TOK_DIV_ASSIGN
%token TOK_MOD_ASSIGN TOK_SHL_ASSIGN TOK_SHR_ASSIGN TOK_USHR_ASSIGN
%token TOK_AND_ASSIGN TOK_OR_ASSIGN TOK_XOR_ASSIGN

/* Canonical dangling-else resolution (ES5.1 12.5) */
%nonassoc LOWER_THAN_ELSE
%nonassoc TOK_ELSE

%start program

/* ========== Non-terminal Types ========== */

%type <sval> ident_opt identifier_name
%type <node> program source_element statement
%type <node> block var_statement empty_statement expr_statement
%type <node> if_statement iteration_statement continue_statement
%type <node> break_statement return_statement with_statement
%type <node> labelled_statement switch_statement throw_statement
%type <node> try_statement debugger_statement
%type <node> function_declaration function_expression
%type <node> var_decl var_decl_no_in
%type <node> case_clause default_clause catch_clause finally_clause
%type <node> property_assignment property_name
%type <node> expr expr_opt expr_no_in expr_no_in_opt expr_no_bf
%type <node> assignment_expr assignment_expr_no_in assignment_expr_no_bf
%type <node> conditional_expr conditional_expr_no_in conditional_expr_no_bf
%type <node> logical_or_expr logical_or_expr_no_in logical_or_expr_no_bf
%type <node> logical_and_expr logical_and_expr_no_in logical_and_expr_no_bf
%type <node> bitwise_or_expr bitwise_or_expr_no_in bitwise_or_expr_no_bf
%type <node> bitwise_xor_expr bitwise_xor_expr_no_in bitwise_xor_expr_no_bf
%type <node> bitwise_and_expr bitwise_and_expr_no_in bitwise_and_expr_no_bf
%type <node> equality_expr equality_expr_no_in equality_expr_no_bf
%type <node> relational_expr relational_expr_no_in relational_expr_no_bf
%type <node> shift_expr shift_expr_no_bf
%type <node> additive_expr additive_expr_no_bf
%type <node> multiplicative_expr multiplicative_expr_no_bf
%type <node> unary_expr unary_expr_no_bf
%type <node> postfix_expr postfix_expr_no_bf
%type <node> lhs_expr lhs_expr_no_bf
%type <node> call_expr call_expr_no_bf
%type <node> member_expr member_expr_no_bf
%type <node> new_expr new_expr_no_bf
%type <node> primary_expr primary_expr_no_bf
%type <node> array_literal object_literal

%type <list> source_elements source_elements_opt
%type <list> statement_list statement_list_opt
%type <list> var_decl_list var_decl_list_no_in
%type <list> case_block case_clauses case_clauses_opt
%type <list> element_list element_list_opt elision elision_opt
%type <list> property_list property_list_opt
%type <list> argument_list argument_list_opt
%type <list> formal_param_list formal_param_list_opt
%type <op> assignment_op

%%

/* Empty marker nonterminal to switch lexer into InputElementRegExp goal. */
set_regexp
    : /* empty */               { set_goal_regexp(); }
    ;

/* =========================================================================
 * Program (ECMA-262 5.1 section 14)
 * ========================================================================= */

program
    : set_regexp source_elements_opt
        { $$ = ast_program($2); parse_result = $$; }
    ;

source_elements_opt
    : /* empty */               { $$ = ast_list_new(); }
    | source_elements           { $$ = $1; }
    ;

source_elements
    : source_element            { $$ = ast_list_single($1); }
    | source_elements source_element
        { ast_list_append($1, $2); $$ = $1; }
    ;

source_element
    : statement                 { $$ = $1; }
    | function_declaration      { $$ = $1; }
    ;

/* =========================================================================
 * Statements (ECMA-262 5.1 section 12)
 * ========================================================================= */

statement
    : block                     { $$ = $1; }
    | var_statement             { $$ = $1; }
    | empty_statement           { $$ = $1; }
    | expr_statement            { $$ = $1; }
    | if_statement              { $$ = $1; }
    | iteration_statement       { $$ = $1; }
    | continue_statement        { $$ = $1; }
    | break_statement           { $$ = $1; }
    | return_statement          { $$ = $1; }
    | with_statement            { $$ = $1; }
    | labelled_statement        { $$ = $1; }
    | switch_statement          { $$ = $1; }
    | throw_statement           { $$ = $1; }
    | try_statement             { $$ = $1; }
    | debugger_statement        { $$ = $1; }
    ;

block
    : '{' statement_list_opt '}'
        { $$ = ast_block($2); }
    ;

statement_list_opt
    : /* empty */               { $$ = ast_list_new(); }
    | statement_list            { $$ = $1; }
    ;

statement_list
    : statement                 { $$ = ast_list_single($1); }
    | statement_list statement  { ast_list_append($1, $2); $$ = $1; }
    ;

/* Variable statement (ES5.1 12.2) */
var_statement
    : TOK_VAR var_decl_list ';' { $$ = ast_var($2); }
    ;

var_decl_list
    : var_decl                  { $$ = ast_list_single($1); }
    | var_decl_list ',' var_decl
        { ast_list_append($1, $3); $$ = $1; }
    ;

var_decl
    : TOK_IDENT
        { $$ = ast_vardecl($1, NULL); free($1); }
    | TOK_IDENT '=' assignment_expr
        { $$ = ast_vardecl($1, $3); free($1); }
    ;

var_decl_list_no_in
    : var_decl_no_in            { $$ = ast_list_single($1); }
    | var_decl_list_no_in ',' var_decl_no_in
        { ast_list_append($1, $3); $$ = $1; }
    ;

var_decl_no_in
    : TOK_IDENT
        { $$ = ast_vardecl($1, NULL); free($1); }
    | TOK_IDENT '=' assignment_expr_no_in
        { $$ = ast_vardecl($1, $3); free($1); }
    ;

empty_statement
    : ';'                       { $$ = ast_empty(); }
    ;

/*
 * ExpressionStatement (ES5.1 12.4):
 * [lookahead not in {'{', 'function'}] Expression ;
 */
expr_statement
    : expr_no_bf ';'            { $$ = ast_expr_stmt($1); }
    ;

/* If statement (ES5.1 12.5) */
if_statement
    : TOK_IF '(' expr ')' set_regexp statement %prec LOWER_THAN_ELSE
        { $$ = ast_if($3, $6, NULL); }
    | TOK_IF '(' expr ')' set_regexp statement TOK_ELSE set_regexp statement
        { $$ = ast_if($3, $6, $9); }
    ;

/* Iteration statements (ES5.1 12.6) */
iteration_statement
    : TOK_DO set_regexp statement TOK_WHILE '(' expr ')' ';'
        { $$ = ast_do_while($3, $6); }
    | TOK_WHILE '(' expr ')' set_regexp statement
        { $$ = ast_while($3, $6); }
    | TOK_FOR '(' expr_no_in_opt ';' expr_opt ';' expr_opt ')' set_regexp
      statement
        { $$ = ast_for($3, $5, $7, $10); }
    | TOK_FOR '(' TOK_VAR var_decl_list_no_in ';' expr_opt ';' expr_opt ')'
      set_regexp statement
        { $$ = ast_for(ast_var($4), $6, $8, $11); }
    | TOK_FOR '(' lhs_expr TOK_IN expr ')' set_regexp statement
        { $$ = ast_for_in($3, $5, $8); }
    | TOK_FOR '(' TOK_VAR var_decl_no_in TOK_IN expr ')' set_regexp statement
        { $$ = ast_for_in(ast_var(ast_list_single($4)), $6, $9); }
    ;

continue_statement
    : TOK_CONTINUE ';'          { $$ = ast_continue(NULL); }
    | TOK_CONTINUE TOK_IDENT ';'
        { $$ = ast_continue($2); free($2); }
    ;

break_statement
    : TOK_BREAK ';'             { $$ = ast_break(NULL); }
    | TOK_BREAK TOK_IDENT ';'   { $$ = ast_break($2); free($2); }
    ;

return_statement
    : TOK_RETURN ';'            { $$ = ast_return(NULL); }
    | TOK_RETURN expr ';'       { $$ = ast_return($2); }
    ;

with_statement
    : TOK_WITH '(' expr ')' set_regexp statement
        { $$ = ast_with($3, $6); }
    ;

labelled_statement
    : TOK_IDENT ':' set_regexp statement
        { $$ = ast_label($1, $4); free($1); }
    ;

/* Switch statement (ES5.1 12.11): at most one default clause allowed */
switch_statement
    : TOK_SWITCH '(' expr ')' case_block
        { $$ = ast_switch($3, $5); }
    ;

case_block
    : '{' case_clauses_opt '}'
        { $$ = $2; }
    | '{' case_clauses_opt default_clause case_clauses_opt '}'
        {
            ast_list_append($2, $3);
            ast_list_append_list($2, $4);
            $$ = $2;
        }
    ;

case_clauses_opt
    : /* empty */               { $$ = ast_list_new(); }
    | case_clauses              { $$ = $1; }
    ;

case_clauses
    : case_clause               { $$ = ast_list_single($1); }
    | case_clauses case_clause  { ast_list_append($1, $2); $$ = $1; }
    ;

case_clause
    : TOK_CASE expr ':' statement_list_opt
        { $$ = ast_case($2, $4); }
    ;

default_clause
    : TOK_DEFAULT ':' statement_list_opt
        { $$ = ast_default($3); }
    ;

throw_statement
    : TOK_THROW expr ';'        { $$ = ast_throw($2); }
    ;

try_statement
    : TOK_TRY block catch_clause
        { $$ = ast_try($2, $3, NULL); }
    | TOK_TRY block finally_clause
        { $$ = ast_try($2, NULL, $3); }
    | TOK_TRY block catch_clause finally_clause
        { $$ = ast_try($2, $3, $4); }
    ;

catch_clause
    : TOK_CATCH '(' TOK_IDENT ')' block
        { $$ = ast_catch($3, $5); free($3); }
    ;

finally_clause
    : TOK_FINALLY block         { $$ = ast_finally($2); }
    ;

debugger_statement
    : TOK_DEBUGGER ';'          { $$ = ast_debugger(); }
    ;

/* =========================================================================
 * Functions (ECMA-262 5.1 section 13)
 * ========================================================================= */

function_declaration
    : TOK_FUNCTION TOK_IDENT '(' formal_param_list_opt ')'
      '{' source_elements_opt '}'
        { $$ = ast_func_decl($2, $4, ast_block($7)); free($2); }
    ;

function_expression
    : TOK_FUNCTION ident_opt '(' formal_param_list_opt ')'
      '{' source_elements_opt '}'
        { $$ = ast_func_expr($2, $4, ast_block($7)); free($2); }
    ;

ident_opt
    : /* empty */               { $$ = NULL; }
    | TOK_IDENT                 { $$ = $1; }
    ;

formal_param_list_opt
    : /* empty */               { $$ = ast_list_new(); }
    | formal_param_list         { $$ = $1; }
    ;

formal_param_list
    : TOK_IDENT
        { $$ = ast_list_single(ast_ident($1)); free($1); }
    | formal_param_list ',' TOK_IDENT
        { ast_list_append($1, ast_ident($3)); free($3); $$ = $1; }
    ;

/* =========================================================================
 * IdentifierName (ECMA-262 5.1 section 7.6)
 * Keywords, future reserved words, and null/true/false are valid property
 * names after `.` and inside object literals.
 * ========================================================================= */

identifier_name
    : TOK_IDENT      { $$ = $1; }
    | TOK_BREAK      { $$ = strdup("break"); }
    | TOK_CASE       { $$ = strdup("case"); }
    | TOK_CATCH      { $$ = strdup("catch"); }
    | TOK_CONTINUE   { $$ = strdup("continue"); }
    | TOK_DEBUGGER   { $$ = strdup("debugger"); }
    | TOK_DEFAULT    { $$ = strdup("default"); }
    | TOK_DELETE     { $$ = strdup("delete"); }
    | TOK_DO         { $$ = strdup("do"); }
    | TOK_ELSE       { $$ = strdup("else"); }
    | TOK_FINALLY    { $$ = strdup("finally"); }
    | TOK_FOR        { $$ = strdup("for"); }
    | TOK_FUNCTION   { $$ = strdup("function"); }
    | TOK_IF         { $$ = strdup("if"); }
    | TOK_IN         { $$ = strdup("in"); }
    | TOK_INSTANCEOF { $$ = strdup("instanceof"); }
    | TOK_NEW        { $$ = strdup("new"); }
    | TOK_RETURN     { $$ = strdup("return"); }
    | TOK_SWITCH     { $$ = strdup("switch"); }
    | TOK_THIS       { $$ = strdup("this"); }
    | TOK_THROW      { $$ = strdup("throw"); }
    | TOK_TRY        { $$ = strdup("try"); }
    | TOK_TYPEOF     { $$ = strdup("typeof"); }
    | TOK_VAR        { $$ = strdup("var"); }
    | TOK_VOID       { $$ = strdup("void"); }
    | TOK_WHILE      { $$ = strdup("while"); }
    | TOK_WITH       { $$ = strdup("with"); }
    | TOK_CLASS      { $$ = strdup("class"); }
    | TOK_CONST      { $$ = strdup("const"); }
    | TOK_ENUM       { $$ = strdup("enum"); }
    | TOK_EXPORT     { $$ = strdup("export"); }
    | TOK_EXTENDS    { $$ = strdup("extends"); }
    | TOK_IMPORT     { $$ = strdup("import"); }
    | TOK_SUPER      { $$ = strdup("super"); }
    | TOK_NULL       { $$ = strdup("null"); }
    | TOK_TRUE       { $$ = strdup("true"); }
    | TOK_FALSE      { $$ = strdup("false"); }
    ;

/* =========================================================================
 * Expressions (ECMA-262 5.1 section 11)
 * ========================================================================= */

expr
    : assignment_expr           { $$ = $1; }
    | expr ',' assignment_expr  { $$ = append_seq($1, $3); }
    ;

expr_opt
    : /* empty */               { $$ = NULL; }
    | expr                      { $$ = $1; }
    ;

expr_no_in
    : assignment_expr_no_in     { $$ = $1; }
    | expr_no_in ',' assignment_expr_no_in
        { $$ = append_seq($1, $3); }
    ;

expr_no_in_opt
    : /* empty */               { $$ = NULL; }
    | expr_no_in                { $$ = $1; }
    ;

expr_no_bf
    : assignment_expr_no_bf     { $$ = $1; }
    | expr_no_bf ',' assignment_expr
        { $$ = append_seq($1, $3); }
    ;

assignment_expr
    : conditional_expr          { $$ = $1; }
    | lhs_expr assignment_op assignment_expr
        { $$ = ast_assign($2, $1, $3); }
    ;

assignment_expr_no_in
    : conditional_expr_no_in    { $$ = $1; }
    | lhs_expr assignment_op assignment_expr_no_in
        { $$ = ast_assign($2, $1, $3); }
    ;

assignment_expr_no_bf
    : conditional_expr_no_bf    { $$ = $1; }
    | lhs_expr_no_bf assignment_op assignment_expr
        { $$ = ast_assign($2, $1, $3); }
    ;

assignment_op
    : '='               { $$ = OP_ASSIGN; }
    | TOK_ADD_ASSIGN    { $$ = OP_ADD_ASSIGN; }
    | TOK_SUB_ASSIGN    { $$ = OP_SUB_ASSIGN; }
    | TOK_MUL_ASSIGN    { $$ = OP_MUL_ASSIGN; }
    | TOK_DIV_ASSIGN    { $$ = OP_DIV_ASSIGN; }
    | TOK_MOD_ASSIGN    { $$ = OP_MOD_ASSIGN; }
    | TOK_SHL_ASSIGN    { $$ = OP_SHL_ASSIGN; }
    | TOK_SHR_ASSIGN    { $$ = OP_SHR_ASSIGN; }
    | TOK_USHR_ASSIGN   { $$ = OP_USHR_ASSIGN; }
    | TOK_AND_ASSIGN    { $$ = OP_AND_ASSIGN; }
    | TOK_OR_ASSIGN     { $$ = OP_OR_ASSIGN; }
    | TOK_XOR_ASSIGN    { $$ = OP_XOR_ASSIGN; }
    ;

conditional_expr
    : logical_or_expr           { $$ = $1; }
    | logical_or_expr '?' assignment_expr ':' assignment_expr
        { $$ = ast_ternary($1, $3, $5); }
    ;

conditional_expr_no_in
    : logical_or_expr_no_in     { $$ = $1; }
    | logical_or_expr_no_in '?' assignment_expr ':' assignment_expr_no_in
        { $$ = ast_ternary($1, $3, $5); }
    ;

conditional_expr_no_bf
    : logical_or_expr_no_bf     { $$ = $1; }
    | logical_or_expr_no_bf '?' assignment_expr ':' assignment_expr
        { $$ = ast_ternary($1, $3, $5); }
    ;

logical_or_expr
    : logical_and_expr          { $$ = $1; }
    | logical_or_expr TOK_OROR logical_and_expr
        { $$ = ast_binop(OP_OR, $1, $3); }
    ;

logical_or_expr_no_in
    : logical_and_expr_no_in    { $$ = $1; }
    | logical_or_expr_no_in TOK_OROR logical_and_expr_no_in
        { $$ = ast_binop(OP_OR, $1, $3); }
    ;

logical_or_expr_no_bf
    : logical_and_expr_no_bf    { $$ = $1; }
    | logical_or_expr_no_bf TOK_OROR logical_and_expr
        { $$ = ast_binop(OP_OR, $1, $3); }
    ;

logical_and_expr
    : bitwise_or_expr           { $$ = $1; }
    | logical_and_expr TOK_ANDAND bitwise_or_expr
        { $$ = ast_binop(OP_AND, $1, $3); }
    ;

logical_and_expr_no_in
    : bitwise_or_expr_no_in     { $$ = $1; }
    | logical_and_expr_no_in TOK_ANDAND bitwise_or_expr_no_in
        { $$ = ast_binop(OP_AND, $1, $3); }
    ;

logical_and_expr_no_bf
    : bitwise_or_expr_no_bf     { $$ = $1; }
    | logical_and_expr_no_bf TOK_ANDAND bitwise_or_expr
        { $$ = ast_binop(OP_AND, $1, $3); }
    ;

bitwise_or_expr
    : bitwise_xor_expr          { $$ = $1; }
    | bitwise_or_expr '|' bitwise_xor_expr
        { $$ = ast_binop(OP_BITOR, $1, $3); }
    ;

bitwise_or_expr_no_in
    : bitwise_xor_expr_no_in    { $$ = $1; }
    | bitwise_or_expr_no_in '|' bitwise_xor_expr_no_in
        { $$ = ast_binop(OP_BITOR, $1, $3); }
    ;

bitwise_or_expr_no_bf
    : bitwise_xor_expr_no_bf    { $$ = $1; }
    | bitwise_or_expr_no_bf '|' bitwise_xor_expr
        { $$ = ast_binop(OP_BITOR, $1, $3); }
    ;

bitwise_xor_expr
    : bitwise_and_expr          { $$ = $1; }
    | bitwise_xor_expr '^' bitwise_and_expr
        { $$ = ast_binop(OP_BITXOR, $1, $3); }
    ;

bitwise_xor_expr_no_in
    : bitwise_and_expr_no_in    { $$ = $1; }
    | bitwise_xor_expr_no_in '^' bitwise_and_expr_no_in
        { $$ = ast_binop(OP_BITXOR, $1, $3); }
    ;

bitwise_xor_expr_no_bf
    : bitwise_and_expr_no_bf    { $$ = $1; }
    | bitwise_xor_expr_no_bf '^' bitwise_and_expr
        { $$ = ast_binop(OP_BITXOR, $1, $3); }
    ;

bitwise_and_expr
    : equality_expr             { $$ = $1; }
    | bitwise_and_expr '&' equality_expr
        { $$ = ast_binop(OP_BITAND, $1, $3); }
    ;

bitwise_and_expr_no_in
    : equality_expr_no_in       { $$ = $1; }
    | bitwise_and_expr_no_in '&' equality_expr_no_in
        { $$ = ast_binop(OP_BITAND, $1, $3); }
    ;

bitwise_and_expr_no_bf
    : equality_expr_no_bf       { $$ = $1; }
    | bitwise_and_expr_no_bf '&' equality_expr
        { $$ = ast_binop(OP_BITAND, $1, $3); }
    ;

equality_expr
    : relational_expr           { $$ = $1; }
    | equality_expr TOK_EQEQ relational_expr
        { $$ = ast_binop(OP_EQ, $1, $3); }
    | equality_expr TOK_NEQ relational_expr
        { $$ = ast_binop(OP_NE, $1, $3); }
    | equality_expr TOK_EQEQEQ relational_expr
        { $$ = ast_binop(OP_STRICTEQ, $1, $3); }
    | equality_expr TOK_NEQEQ relational_expr
        { $$ = ast_binop(OP_STRICTNE, $1, $3); }
    ;

equality_expr_no_in
    : relational_expr_no_in     { $$ = $1; }
    | equality_expr_no_in TOK_EQEQ relational_expr_no_in
        { $$ = ast_binop(OP_EQ, $1, $3); }
    | equality_expr_no_in TOK_NEQ relational_expr_no_in
        { $$ = ast_binop(OP_NE, $1, $3); }
    | equality_expr_no_in TOK_EQEQEQ relational_expr_no_in
        { $$ = ast_binop(OP_STRICTEQ, $1, $3); }
    | equality_expr_no_in TOK_NEQEQ relational_expr_no_in
        { $$ = ast_binop(OP_STRICTNE, $1, $3); }
    ;

equality_expr_no_bf
    : relational_expr_no_bf     { $$ = $1; }
    | equality_expr_no_bf TOK_EQEQ relational_expr
        { $$ = ast_binop(OP_EQ, $1, $3); }
    | equality_expr_no_bf TOK_NEQ relational_expr
        { $$ = ast_binop(OP_NE, $1, $3); }
    | equality_expr_no_bf TOK_EQEQEQ relational_expr
        { $$ = ast_binop(OP_STRICTEQ, $1, $3); }
    | equality_expr_no_bf TOK_NEQEQ relational_expr
        { $$ = ast_binop(OP_STRICTNE, $1, $3); }
    ;

relational_expr
    : shift_expr                { $$ = $1; }
    | relational_expr '<' shift_expr
        { $$ = ast_binop(OP_LT, $1, $3); }
    | relational_expr '>' shift_expr
        { $$ = ast_binop(OP_GT, $1, $3); }
    | relational_expr TOK_LE shift_expr
        { $$ = ast_binop(OP_LE, $1, $3); }
    | relational_expr TOK_GE shift_expr
        { $$ = ast_binop(OP_GE, $1, $3); }
    | relational_expr TOK_INSTANCEOF shift_expr
        { $$ = ast_binop(OP_INSTANCEOF, $1, $3); }
    | relational_expr TOK_IN shift_expr
        { $$ = ast_binop(OP_IN, $1, $3); }
    ;

relational_expr_no_in
    : shift_expr                { $$ = $1; }
    | relational_expr_no_in '<' shift_expr
        { $$ = ast_binop(OP_LT, $1, $3); }
    | relational_expr_no_in '>' shift_expr
        { $$ = ast_binop(OP_GT, $1, $3); }
    | relational_expr_no_in TOK_LE shift_expr
        { $$ = ast_binop(OP_LE, $1, $3); }
    | relational_expr_no_in TOK_GE shift_expr
        { $$ = ast_binop(OP_GE, $1, $3); }
    | relational_expr_no_in TOK_INSTANCEOF shift_expr
        { $$ = ast_binop(OP_INSTANCEOF, $1, $3); }
    ;

relational_expr_no_bf
    : shift_expr_no_bf          { $$ = $1; }
    | relational_expr_no_bf '<' shift_expr
        { $$ = ast_binop(OP_LT, $1, $3); }
    | relational_expr_no_bf '>' shift_expr
        { $$ = ast_binop(OP_GT, $1, $3); }
    | relational_expr_no_bf TOK_LE shift_expr
        { $$ = ast_binop(OP_LE, $1, $3); }
    | relational_expr_no_bf TOK_GE shift_expr
        { $$ = ast_binop(OP_GE, $1, $3); }
    | relational_expr_no_bf TOK_INSTANCEOF shift_expr
        { $$ = ast_binop(OP_INSTANCEOF, $1, $3); }
    | relational_expr_no_bf TOK_IN shift_expr
        { $$ = ast_binop(OP_IN, $1, $3); }
    ;

shift_expr
    : additive_expr             { $$ = $1; }
    | shift_expr TOK_SHL additive_expr
        { $$ = ast_binop(OP_SHL, $1, $3); }
    | shift_expr TOK_SHR additive_expr
        { $$ = ast_binop(OP_SHR, $1, $3); }
    | shift_expr TOK_USHR additive_expr
        { $$ = ast_binop(OP_USHR, $1, $3); }
    ;

shift_expr_no_bf
    : additive_expr_no_bf       { $$ = $1; }
    | shift_expr_no_bf TOK_SHL additive_expr
        { $$ = ast_binop(OP_SHL, $1, $3); }
    | shift_expr_no_bf TOK_SHR additive_expr
        { $$ = ast_binop(OP_SHR, $1, $3); }
    | shift_expr_no_bf TOK_USHR additive_expr
        { $$ = ast_binop(OP_USHR, $1, $3); }
    ;

additive_expr
    : multiplicative_expr       { $$ = $1; }
    | additive_expr '+' multiplicative_expr
        { $$ = ast_binop(OP_ADD, $1, $3); }
    | additive_expr '-' multiplicative_expr
        { $$ = ast_binop(OP_SUB, $1, $3); }
    ;

additive_expr_no_bf
    : multiplicative_expr_no_bf { $$ = $1; }
    | additive_expr_no_bf '+' multiplicative_expr
        { $$ = ast_binop(OP_ADD, $1, $3); }
    | additive_expr_no_bf '-' multiplicative_expr
        { $$ = ast_binop(OP_SUB, $1, $3); }
    ;

multiplicative_expr
    : unary_expr                { $$ = $1; }
    | multiplicative_expr '*' unary_expr
        { $$ = ast_binop(OP_MUL, $1, $3); }
    | multiplicative_expr '/' unary_expr
        { $$ = ast_binop(OP_DIV, $1, $3); }
    | multiplicative_expr '%' unary_expr
        { $$ = ast_binop(OP_MOD, $1, $3); }
    ;

multiplicative_expr_no_bf
    : unary_expr_no_bf          { $$ = $1; }
    | multiplicative_expr_no_bf '*' unary_expr
        { $$ = ast_binop(OP_MUL, $1, $3); }
    | multiplicative_expr_no_bf '/' unary_expr
        { $$ = ast_binop(OP_DIV, $1, $3); }
    | multiplicative_expr_no_bf '%' unary_expr
        { $$ = ast_binop(OP_MOD, $1, $3); }
    ;

unary_expr
    : postfix_expr              { $$ = $1; }
    | TOK_DELETE unary_expr     { $$ = ast_unaryop(OP_DELETE, $2); }
    | TOK_VOID unary_expr       { $$ = ast_unaryop(OP_VOID, $2); }
    | TOK_TYPEOF unary_expr     { $$ = ast_unaryop(OP_TYPEOF, $2); }
    | TOK_INC unary_expr        { $$ = ast_unaryop(OP_PREINC, $2); }
    | TOK_DEC unary_expr        { $$ = ast_unaryop(OP_PREDEC, $2); }
    | '+' unary_expr            { $$ = ast_unaryop(OP_POS, $2); }
    | '-' unary_expr            { $$ = ast_unaryop(OP_NEG, $2); }
    | '~' unary_expr            { $$ = ast_unaryop(OP_BITNOT, $2); }
    | '!' unary_expr            { $$ = ast_unaryop(OP_NOT, $2); }
    ;

unary_expr_no_bf
    : postfix_expr_no_bf        { $$ = $1; }
    | TOK_DELETE unary_expr     { $$ = ast_unaryop(OP_DELETE, $2); }
    | TOK_VOID unary_expr       { $$ = ast_unaryop(OP_VOID, $2); }
    | TOK_TYPEOF unary_expr     { $$ = ast_unaryop(OP_TYPEOF, $2); }
    | TOK_INC unary_expr        { $$ = ast_unaryop(OP_PREINC, $2); }
    | TOK_DEC unary_expr        { $$ = ast_unaryop(OP_PREDEC, $2); }
    | '+' unary_expr            { $$ = ast_unaryop(OP_POS, $2); }
    | '-' unary_expr            { $$ = ast_unaryop(OP_NEG, $2); }
    | '~' unary_expr            { $$ = ast_unaryop(OP_BITNOT, $2); }
    | '!' unary_expr            { $$ = ast_unaryop(OP_NOT, $2); }
    ;

postfix_expr
    : lhs_expr                  { $$ = $1; }
    | lhs_expr TOK_INC          { $$ = ast_unaryop(OP_POSTINC, $1); }
    | lhs_expr TOK_DEC          { $$ = ast_unaryop(OP_POSTDEC, $1); }
    ;

postfix_expr_no_bf
    : lhs_expr_no_bf            { $$ = $1; }
    | lhs_expr_no_bf TOK_INC    { $$ = ast_unaryop(OP_POSTINC, $1); }
    | lhs_expr_no_bf TOK_DEC    { $$ = ast_unaryop(OP_POSTDEC, $1); }
    ;

lhs_expr
    : new_expr                  { $$ = $1; }
    | call_expr                 { $$ = $1; }
    ;

lhs_expr_no_bf
    : new_expr_no_bf            { $$ = $1; }
    | call_expr_no_bf           { $$ = $1; }
    ;

new_expr
    : member_expr               { $$ = $1; }
    | TOK_NEW new_expr          { $$ = ast_new($2, NULL); }
    ;

new_expr_no_bf
    : member_expr_no_bf         { $$ = $1; }
    | TOK_NEW new_expr          { $$ = ast_new($2, NULL); }
    ;

call_expr
    : member_expr '(' argument_list_opt ')'
        { $$ = ast_call($1, $3); }
    | call_expr '(' argument_list_opt ')'
        { $$ = ast_call($1, $3); }
    | call_expr '[' expr ']'
        { $$ = ast_subscript($1, $3); }
    | call_expr '.' identifier_name
        { $$ = ast_member($1, $3); free($3); }
    ;

call_expr_no_bf
    : member_expr_no_bf '(' argument_list_opt ')'
        { $$ = ast_call($1, $3); }
    | call_expr_no_bf '(' argument_list_opt ')'
        { $$ = ast_call($1, $3); }
    | call_expr_no_bf '[' expr ']'
        { $$ = ast_subscript($1, $3); }
    | call_expr_no_bf '.' identifier_name
        { $$ = ast_member($1, $3); free($3); }
    ;

member_expr
    : primary_expr              { $$ = $1; }
    | function_expression       { $$ = $1; }
    | member_expr '[' expr ']'  { $$ = ast_subscript($1, $3); }
    | member_expr '.' identifier_name
        { $$ = ast_member($1, $3); free($3); }
    | TOK_NEW member_expr '(' argument_list_opt ')'
        { $$ = ast_new($2, $4); }
    ;

member_expr_no_bf
    : primary_expr_no_bf        { $$ = $1; }
    | member_expr_no_bf '[' expr ']'
        { $$ = ast_subscript($1, $3); }
    | member_expr_no_bf '.' identifier_name
        { $$ = ast_member($1, $3); free($3); }
    | TOK_NEW member_expr '(' argument_list_opt ')'
        { $$ = ast_new($2, $4); }
    ;

argument_list_opt
    : /* empty */               { $$ = ast_list_new(); }
    | argument_list             { $$ = $1; }
    ;

argument_list
    : assignment_expr           { $$ = ast_list_single($1); }
    | argument_list ',' assignment_expr
        { ast_list_append($1, $3); $$ = $1; }
    ;

primary_expr
    : primary_expr_no_bf        { $$ = $1; }
    | object_literal            { $$ = $1; }
    ;

primary_expr_no_bf
    : TOK_THIS                  { $$ = ast_this(); }
    | TOK_IDENT                 { $$ = ast_ident($1); free($1); }
    | TOK_NULL                  { $$ = ast_null(); }
    | TOK_TRUE                  { $$ = ast_bool(1); }
    | TOK_FALSE                 { $$ = ast_bool(0); }
    | TOK_NUM                   { $$ = ast_num($1, NULL); }
    | TOK_STR                   { $$ = ast_str($1); free($1); }
    | TOK_REGEXP
        {
            $$ = ast_regexp($1.pattern, $1.flags);
            free($1.pattern);
            free($1.flags);
        }
    | array_literal             { $$ = $1; }
    | '(' expr ')'              { $$ = $2; }
    ;

/* Array literal preserving exact elision count (ES5.1 11.1.4) */
array_literal
    : '[' element_list_opt ']'
        { $$ = ast_array($2); }
    | '[' element_list ',' elision_opt ']'
        {
            if ($4)
                ast_list_append_list($2, $4);
            $$ = ast_array($2);
        }
    | '[' elision ']'
        { $$ = ast_array($2); }
    ;

element_list_opt
    : /* empty */               { $$ = ast_list_new(); }
    | element_list              { $$ = $1; }
    ;

element_list
    : elision_opt assignment_expr
        {
            $$ = $1 ? $1 : ast_list_new();
            ast_list_append($$, $2);
        }
    | element_list ',' elision_opt assignment_expr
        {
            if ($3)
                ast_list_append_list($1, $3);
            ast_list_append($1, $4);
            $$ = $1;
        }
    ;

elision_opt
    : /* empty */               { $$ = NULL; }
    | elision                   { $$ = $1; }
    ;

elision
    : ','                       { $$ = ast_list_single(ast_elision()); }
    | elision ','
        { ast_list_append($1, ast_elision()); $$ = $1; }
    ;

/* Object literal with IdentifierName keys and getters/setters (ES5.1 11.1.5) */
object_literal
    : '{' property_list_opt '}' { $$ = ast_object($2); }
    | '{' property_list ',' '}' { $$ = ast_object($2); }
    ;

property_list_opt
    : /* empty */               { $$ = ast_list_new(); }
    | property_list             { $$ = $1; }
    ;

property_list
    : property_assignment       { $$ = ast_list_single($1); }
    | property_list ',' property_assignment
        { ast_list_append($1, $3); $$ = $1; }
    ;

property_assignment
    : property_name ':' assignment_expr
        { $$ = ast_prop(PROP_INIT, $1, $3); }
    | TOK_IDENT property_name '(' ')' '{' source_elements_opt '}'
        {
            if (strcmp($1, "get") != 0) {
                yyerror("expected 'get' with zero parameters");
                free($1);
                ast_free($2);
                ast_list_free($6);
                YYERROR;
            }
            free($1);
            $$ = ast_prop(PROP_GET, $2,
                          ast_func_expr(NULL, ast_list_new(), ast_block($6)));
        }
    | TOK_IDENT property_name '(' TOK_IDENT ')' '{' source_elements_opt '}'
        {
            if (strcmp($1, "set") != 0) {
                yyerror("expected 'set' with one parameter");
                free($1);
                free($4);
                ast_free($2);
                ast_list_free($7);
                YYERROR;
            }
            free($1);
            AstList *params = ast_list_single(ast_ident($4));
            free($4);
            $$ = ast_prop(PROP_SET, $2,
                          ast_func_expr(NULL, params, ast_block($7)));
        }
    ;

property_name
    : identifier_name           { $$ = ast_ident($1); free($1); }
    | TOK_STR                   { $$ = ast_str($1); free($1); }
    | TOK_NUM                   { $$ = ast_num($1, NULL); }
    ;

%%

void yyerror(const char *msg) {
    parse_errors++;
    fprintf(stderr, "%s:%d:%d: error: %s\n",
            lex_filename ? lex_filename : "<stdin>",
            lex_lineno, lex_col, msg);
}
