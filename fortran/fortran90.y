/*
 * fortran90.y - Portable POSIX yacc grammar for ISO/IEC 1539:1991 (Fortran 90)
 *
 * Paired with the hand-written tokenizer in `tokenizer.c`, which handles
 * free-form (.f90) & fixed-form (.f) source forms, continuations, semicolon
 * statement splitting, and A. H. J. Sale (1971) statement-head classification.
 *
 * Key LALR(1) techniques demonstrated for study:
 *   1. Unified `call_or_subscript` rule (ISO F90 R611 / R1210):
 *      Array references, array sections, substrings, and function calls share
 *      identical `name(...)` syntax in Fortran and are disambiguated
 *      semantically, eliminating the classic R/R conflict.
 *   2. Sale-style statement-head disambiguation in `tokenizer.c`:
 *      Unreserved keywords used on an assignment LHS (`REAL(1) = 5.0`,
 *      `DO = 1`, `FORMAT(1) = 2`) tokenize as `NAME`, keeping `fortran90.y`
 *      conflict-free while preserving unreserved keyword semantics.
 *   3. Stratified expression precedence (ISO F90 7.2):
 *      Defined unary > `**` > `*`/`/` > unary & binary `+`/`-` > `//` >
 *      non-associative relational > `.NOT.` > `.AND.` > `.OR.` >
 *      `.EQV.`/`.NEQV.` > defined binary.
 *
 * Conflicts: 0 shift/reduce, 0 reduce/reduce.
 */

%{
#include <stdbool.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include "ast.h"
#include "tokenizer.h"

extern int yylex(void);
extern int lex_lineno;
extern void yyerror(const char *s);

AstNode *parsed_ast = NULL;
int parse_errors = 0;

typedef struct {
    char *name;
    AstList *args;
    AstNode *result_type;
    char *result_name;
    bool is_recursive;
} SubprogHeader;

static double ast_const_double(const AstNode *n) {
    if (!n)
        return 0.0;
    if (n->kind == AST_INT)
        return (double)n->data.int_val;
    if (n->kind == AST_REAL)
        return n->data.real_val;
    if (n->kind == AST_UNARYOP && n->data.unaryop.op == FOP_NEG)
        return -ast_const_double(n->data.unaryop.operand);
    if (n->kind == AST_UNARYOP && n->data.unaryop.op == FOP_POS)
        return ast_const_double(n->data.unaryop.operand);
    return 0.0;
}
%}

/* ========== Semantic Value Union ========== */

%union {
    long long ival;
    double dval;
    char *sval;
    NameToken name;
    AstNode *node;
    AstList *list;
    struct {
        AstList *spec;
        AstList *exec;
    } body;
    struct {
        char *name;
        AstList *args;
        AstNode *result_type;
        char *result_name;
        bool is_recursive;
    } hdr;
}

/* ========== Tokens (ISO/IEC 1539:1991 section 3) ========== */

%token <name> NAME
%token <ival> INT_LIT
%token <dval> REAL_LIT
%token <sval> CHAR_LIT BOZ_LIT FORMAT_SPEC DEFINED_OP
%token EOS LEX_ERROR

/* Multi-character operators & delimiters */
%token COLONCOLON ARROW STARSTAR SLASHSLASH LPAREN_SLASH SLASH_RPAREN
%token EQEQ SLASHEQ LTEQ GTEQ

/* Dot operators and logical constants */
%token OP_NOT OP_AND OP_OR OP_EQV OP_NEQV
%token OP_EQ OP_NE OP_LT OP_LE OP_GT OP_GE
%token OP_TRUE OP_FALSE

/* Keywords */
%token <name> KW_PROGRAM_TOK KW_END_TOK KW_INTEGER_TOK KW_REAL_TOK
%token <name> KW_DOUBLE_TOK KW_PRECISION_TOK KW_COMPLEX_TOK KW_CHARACTER_TOK
%token <name> KW_LOGICAL_TOK KW_IMPLICIT_TOK KW_NONE_TOK
%token <name> KW_IF_TOK KW_THEN_TOK KW_ELSE_TOK KW_ELSEIF_TOK KW_ENDIF_TOK
%token <name> KW_DO_TOK KW_WHILE_TOK KW_ENDDO_TOK
%token <name> KW_PRINT_TOK KW_CALL_TOK KW_CONTINUE_TOK KW_CYCLE_TOK
%token <name> KW_EXIT_TOK KW_RETURN_TOK KW_STOP_TOK
%token <name> KW_PARAMETER_TOK KW_ALLOCATABLE_TOK KW_POINTER_TOK
%token <name> KW_TARGET_TOK KW_SAVE_TOK KW_INTENT_TOK KW_IN_TOK KW_OUT_TOK
%token <name> KW_INOUT_TOK KW_OPTIONAL_TOK KW_DIMENSION_TOK KW_KIND_TOK
%token <name> KW_LEN_TOK KW_SUBROUTINE_TOK KW_FUNCTION_TOK KW_CONTAINS_TOK
%token <name> KW_RESULT_TOK KW_RECURSIVE_TOK
%token <name> KW_READ_TOK KW_WRITE_TOK KW_OPEN_TOK KW_CLOSE_TOK
%token <name> KW_INQUIRE_TOK KW_BACKSPACE_TOK KW_REWIND_TOK KW_ENDFILE_TOK
%token <name> KW_FORMAT_TOK KW_MODULE_TOK KW_USE_TOK KW_ONLY_TOK
%token <name> KW_INTERFACE_TOK KW_PROCEDURE_TOK
%token <name> KW_SELECT_TOK KW_CASE_TOK KW_DEFAULT_TOK KW_ENDSELECT_TOK
%token <name> KW_WHERE_TOK KW_ELSEWHERE_TOK KW_ENDWHERE_TOK
%token <name> KW_GOTO_TOK KW_GO_TOK KW_TO_TOK KW_PAUSE_TOK
%token <name> KW_TYPE_TOK KW_SEQUENCE_TOK KW_DATA_TOK KW_COMMON_TOK
%token <name> KW_EQUIVALENCE_TOK KW_NAMELIST_TOK KW_EXTERNAL_TOK
%token <name> KW_INTRINSIC_TOK KW_PUBLIC_TOK KW_PRIVATE_TOK
%token <name> KW_ALLOCATE_TOK KW_DEALLOCATE_TOK KW_NULLIFY_TOK KW_STAT_TOK
%token <name> KW_BLOCK_TOK KW_ENTRY_TOK KW_OPERATOR_TOK KW_ASSIGNMENT_TOK
%token <name> KW_ASSIGN_TOK KW_INCLUDE_TOK

%start program

/* ========== Non-terminal Types ========== */

%type <name> name lhs_name kw_ident decl_name
%type <dval> signed_num
%type <hdr> subroutine_stmt function_stmt
%type <body> program_body
%type <node> program program_unit main_program program_stmt
%type <node> subroutine_subprogram function_subprogram module block_data
%type <node> module_stmt block_data_stmt contains_part internal_subprogram
%type <node> specification_part body_spec_stmt body_exec_stmt
%type <node> headerless_first_stmt
%type <node> execution_part executable_stmt action_stmt unit_expr
%type <node> type_declaration_stmt implicit_stmt implicit_spec
%type <node> implicit_type_name parameter_stmt parameter_def
%type <node> type_spec intrinsic_type_spec kind_selector char_selector
%type <node> attr_spec entity_decl attr_stmt
%type <node> assignment_stmt pointer_assignment_stmt if_stmt print_stmt
%type <node> call_stmt if_construct if_then_stmt else_if_stmt
%type <node> do_construct do_stmt labeled_do_stmt
%type <node> select_case_construct select_case_stmt case_stmt case_selector
%type <node> where_construct where_construct_stmt masked_elsewhere_stmt
%type <node> where_stmt
%type <node> goto_stmt computed_goto_stmt arithmetic_if_stmt pause_stmt
%type <node> assign_stmt assigned_goto_stmt labeled_stmt
%type <node> read_stmt write_stmt open_stmt close_stmt inquire_stmt
%type <node> backspace_stmt rewind_stmt endfile_stmt
%type <node> io_control_spec
%type <node> use_stmt rename only generic_spec defined_operator
%type <node> interface_block interface_stmt interface_spec
%type <node> module_procedure_stmt
%type <node> derived_type_def derived_type_stmt component_def
%type <node> data_stmt data_stmt_set data_object data_value data_literal
%type <node> common_stmt equivalence_stmt equivalence_set
%type <node> namelist_stmt save_stmt save_item
%type <node> external_stmt intrinsic_stmt access_stmt dimension_stmt
%type <node> dimension_decl allocate_stmt deallocate_stmt nullify_stmt
%type <node> allocation entry_stmt format_stmt include_stmt
%type <node> expr equiv_expr or_expr and_expr not_expr rel_expr concat_expr
%type <node> add_expr mult_expr power_expr defined_unary_expr primary
%type <node> designator lhs_designator arg_or_subscript section_subscript
%type <node> do_spec

%type <list> program_unit_list module_spec_list spec_stmt_list
%type <list> exec_stmt_list else_if_list internal_subprogram_list
%type <list> implicit_spec_list letter_spec_list parameter_def_list
%type <list> attr_spec_list entity_decl_list dummy_arg_list name_list
%type <list> arg_or_subscript_list section_subscript_list actual_arg_list
%type <list> io_control_list io_item_list rename_list only_list
%type <list> interface_body case_block_list case_selector_list
%type <list> where_body_list masked_elsewhere_list label_list
%type <list> component_def_list data_stmt_set_list data_object_list
%type <list> data_value_list common_items common_object_list
%type <list> equivalence_set_list namelist_items save_item_list
%type <list> dimension_decl_list allocation_list paren_expr_list
%type <list> access_id_list

%%

/* =========================================================================
 * Identifiers & Unreserved Keywords (ISO F90 2.5.2)
 *
 * `lhs_name` omits statement-starting keywords (`INTEGER`, `REAL`, etc.);
 * `tokenizer.c` already classifies `REAL(1) = 5.0` or `DO = 1` as `NAME`
 * via Sale's statement-head lookahead. `name` allows type/attribute keywords
 * inside expressions and argument lists.
 * ========================================================================= */

lhs_name
    : NAME                { $$ = $1; }
    | KW_DOUBLE_TOK       { $$ = $1; }
    | KW_PRECISION_TOK    { $$ = $1; }
    | KW_KIND_TOK         { $$ = $1; }
    | KW_LEN_TOK          { $$ = $1; }
    | KW_IN_TOK           { $$ = $1; }
    | KW_OUT_TOK          { $$ = $1; }
    | KW_INOUT_TOK        { $$ = $1; }
    | KW_RESULT_TOK       { $$ = $1; }
    | KW_RECURSIVE_TOK    { $$ = $1; }
    | KW_ONLY_TOK         { $$ = $1; }
    | KW_PROCEDURE_TOK    { $$ = $1; }
    | KW_DEFAULT_TOK      { $$ = $1; }
    | KW_SEQUENCE_TOK     { $$ = $1; }
    | KW_STAT_TOK         { $$ = $1; }
    | KW_OPERATOR_TOK     { $$ = $1; }
    | KW_ASSIGNMENT_TOK   { $$ = $1; }
    | KW_NONE_TOK         { $$ = $1; }
    ;

name
    : lhs_name            { $$ = $1; }
    | KW_INTEGER_TOK      { $$ = $1; }
    | KW_REAL_TOK         { $$ = $1; }
    | KW_COMPLEX_TOK      { $$ = $1; }
    | KW_CHARACTER_TOK    { $$ = $1; }
    | KW_LOGICAL_TOK      { $$ = $1; }
    | KW_PARAMETER_TOK    { $$ = $1; }
    | KW_ALLOCATABLE_TOK  { $$ = $1; }
    | KW_POINTER_TOK      { $$ = $1; }
    | KW_TARGET_TOK       { $$ = $1; }
    | KW_OPTIONAL_TOK     { $$ = $1; }
    | KW_DIMENSION_TOK    { $$ = $1; }
    ;

/* Extended keyword identifier allowed as I/O specifier keys (`END=`, `READ=`). */
kw_ident
    : name                { $$ = $1; }
    | KW_END_TOK          { $$ = $1; }
    | KW_READ_TOK         { $$ = $1; }
    | KW_WRITE_TOK        { $$ = $1; }
    | KW_OPEN_TOK         { $$ = $1; }
    | KW_CLOSE_TOK        { $$ = $1; }
    | KW_TYPE_TOK         { $$ = $1; }
    | KW_FORMAT_TOK       { $$ = $1; }
    | KW_SAVE_TOK         { $$ = $1; }
    | KW_DATA_TOK         { $$ = $1; }
    ;

/* Unreserved keywords allowed as declared variable names in `type :: name`. */
decl_name
    : kw_ident            { $$ = $1; }
    | KW_DO_TOK           { $$ = $1; }
    | KW_IF_TOK           { $$ = $1; }
    | KW_CASE_TOK         { $$ = $1; }
    | KW_STOP_TOK         { $$ = $1; }
    | KW_CALL_TOK         { $$ = $1; }
    | KW_EXIT_TOK         { $$ = $1; }
    | KW_CYCLE_TOK        { $$ = $1; }
    | KW_RETURN_TOK       { $$ = $1; }
    | KW_PRINT_TOK        { $$ = $1; }
    | KW_USE_TOK          { $$ = $1; }
    ;

/* =========================================================================
 * Program Units (ISO F90 section 11 & 12, R201-R202)
 * ========================================================================= */

program
    : program_unit_list
        { $$ = ast_translation_unit($1); parsed_ast = $$; }
    ;

program_unit_list
    : program_unit
        { $$ = ast_list_single($1); }
    | program_unit_list program_unit
        { ast_list_append($1, $2); $$ = $1; }
    ;

program_unit
    : main_program          { $$ = $1; }
    | subroutine_subprogram { $$ = $1; }
    | function_subprogram   { $$ = $1; }
    | module                { $$ = $1; }
    | block_data            { $$ = $1; }
    ;

/* Main program (ISO F90 R1101): optional PROGRAM header and CONTAINS part */
main_program
    : program_stmt program_body end_program_stmt
        {
            AstNode *spec = $2.spec ? ast_spec_part($2.spec) : NULL;
            AstNode *exec = $2.exec ? ast_exec_part($2.exec) : NULL;
            $$ = ast_program($1->data.name.id, spec, exec, NULL);
            ast_free($1);
        }
    | program_stmt program_body contains_part end_program_stmt
        {
            AstNode *spec = $2.spec ? ast_spec_part($2.spec) : NULL;
            AstNode *exec = $2.exec ? ast_exec_part($2.exec) : NULL;
            AstList *subs = $3->data.contains.subprograms;
            $3->data.contains.subprograms = NULL;
            ast_free($3);
            $$ = ast_program($1->data.name.id, spec, exec, subs);
            ast_free($1);
        }
    | headerless_first_stmt program_body end_program_stmt
        {
            AstList *el = $2.exec ? $2.exec : ast_list_new();
            AstList *all = ast_list_single($1);
            for (int i = 0; i < el->count; i++)
                ast_list_append(all, el->items[i]);
            free(el->items);
            free(el);
            AstNode *spec = $2.spec ? ast_spec_part($2.spec) : NULL;
            $$ = ast_program(NULL, spec, ast_exec_part(all), NULL);
        }
    ;

/*
 * First statement of a headerless main program (starts unambiguously without
 * colliding with `type_spec FUNCTION` or `RECURSIVE SUBROUTINE`).
 */
headerless_first_stmt
    : implicit_stmt             { $$ = $1; }
    | use_stmt                  { $$ = $1; }
    | parameter_stmt            { $$ = $1; }
    | print_stmt                { $$ = $1; }
    | call_stmt                 { $$ = $1; }
    | assignment_stmt           { $$ = $1; }
    | if_construct              { $$ = $1; }
    | do_construct              { $$ = $1; }
    | write_stmt                { $$ = $1; }
    | read_stmt                 { $$ = $1; }
    ;

program_stmt
    : KW_PROGRAM_TOK name EOS
        { $$ = ast_name($2.str); }
    ;

end_program_stmt
    : KW_END_TOK EOS
    | KW_END_TOK KW_PROGRAM_TOK EOS
    | KW_END_TOK KW_PROGRAM_TOK name EOS
    ;

/* Subroutine subprogram (ISO F90 R1219) */
subroutine_subprogram
    : subroutine_stmt program_body end_subroutine_stmt
        {
            AstNode *spec = $2.spec ? ast_spec_part($2.spec) : NULL;
            AstNode *exec = $2.exec ? ast_exec_part($2.exec) : NULL;
            $$ = ast_subroutine($1.name, $1.args, spec, exec, NULL,
                                $1.is_recursive);
        }
    | subroutine_stmt program_body contains_part end_subroutine_stmt
        {
            AstNode *spec = $2.spec ? ast_spec_part($2.spec) : NULL;
            AstNode *exec = $2.exec ? ast_exec_part($2.exec) : NULL;
            AstList *subs = $3->data.contains.subprograms;
            $3->data.contains.subprograms = NULL;
            ast_free($3);
            $$ = ast_subroutine($1.name, $1.args, spec, exec, subs,
                                $1.is_recursive);
        }
    ;

subroutine_stmt
    : KW_SUBROUTINE_TOK name EOS
        { $$.name = $2.str; $$.args = NULL; $$.result_type = NULL;
          $$.result_name = NULL; $$.is_recursive = false; }
    | KW_SUBROUTINE_TOK name '(' ')' EOS
        { $$.name = $2.str; $$.args = ast_list_new(); $$.result_type = NULL;
          $$.result_name = NULL; $$.is_recursive = false; }
    | KW_SUBROUTINE_TOK name '(' dummy_arg_list ')' EOS
        { $$.name = $2.str; $$.args = $4; $$.result_type = NULL;
          $$.result_name = NULL; $$.is_recursive = false; }
    | KW_RECURSIVE_TOK KW_SUBROUTINE_TOK name EOS
        { $$.name = $3.str; $$.args = NULL; $$.result_type = NULL;
          $$.result_name = NULL; $$.is_recursive = true; }
    | KW_RECURSIVE_TOK KW_SUBROUTINE_TOK name '(' ')' EOS
        { $$.name = $3.str; $$.args = ast_list_new(); $$.result_type = NULL;
          $$.result_name = NULL; $$.is_recursive = true; }
    | KW_RECURSIVE_TOK KW_SUBROUTINE_TOK name '(' dummy_arg_list ')' EOS
        { $$.name = $3.str; $$.args = $5; $$.result_type = NULL;
          $$.result_name = NULL; $$.is_recursive = true; }
    ;

end_subroutine_stmt
    : KW_END_TOK EOS
    | KW_END_TOK KW_SUBROUTINE_TOK EOS
    | KW_END_TOK KW_SUBROUTINE_TOK name EOS
    ;

dummy_arg_list
    : name
        { $$ = ast_list_single(ast_name($1.str)); }
    | '*'
        { $$ = ast_list_single(ast_name("*")); }
    | dummy_arg_list ',' name
        { ast_list_append($1, ast_name($3.str)); $$ = $1; }
    | dummy_arg_list ',' '*'
        { ast_list_append($1, ast_name("*")); $$ = $1; }
    ;

/* Function subprogram (ISO F90 R1215) */
function_subprogram
    : function_stmt program_body end_function_stmt
        {
            AstNode *spec = $2.spec ? ast_spec_part($2.spec) : NULL;
            AstNode *exec = $2.exec ? ast_exec_part($2.exec) : NULL;
            $$ = ast_function($1.name, $1.args, $1.result_type, $1.result_name,
                              spec, exec, NULL, $1.is_recursive);
        }
    | function_stmt program_body contains_part end_function_stmt
        {
            AstNode *spec = $2.spec ? ast_spec_part($2.spec) : NULL;
            AstNode *exec = $2.exec ? ast_exec_part($2.exec) : NULL;
            AstList *subs = $3->data.contains.subprograms;
            $3->data.contains.subprograms = NULL;
            ast_free($3);
            $$ = ast_function($1.name, $1.args, $1.result_type, $1.result_name,
                              spec, exec, subs, $1.is_recursive);
        }
    ;

function_stmt
    : KW_FUNCTION_TOK name '(' ')' EOS
        { $$.name = $2.str; $$.args = ast_list_new(); $$.result_type = NULL;
          $$.result_name = NULL; $$.is_recursive = false; }
    | KW_FUNCTION_TOK name '(' dummy_arg_list ')' EOS
        { $$.name = $2.str; $$.args = $4; $$.result_type = NULL;
          $$.result_name = NULL; $$.is_recursive = false; }
    | KW_FUNCTION_TOK name '(' ')' KW_RESULT_TOK '(' name ')' EOS
        { $$.name = $2.str; $$.args = ast_list_new(); $$.result_type = NULL;
          $$.result_name = $7.str; $$.is_recursive = false; }
    | KW_FUNCTION_TOK name '(' dummy_arg_list ')' KW_RESULT_TOK '(' name ')' EOS
        { $$.name = $2.str; $$.args = $4; $$.result_type = NULL;
          $$.result_name = $8.str; $$.is_recursive = false; }
    | type_spec KW_FUNCTION_TOK name '(' ')' EOS
        { $$.name = $3.str; $$.args = ast_list_new(); $$.result_type = $1;
          $$.result_name = NULL; $$.is_recursive = false; }
    | type_spec KW_FUNCTION_TOK name '(' dummy_arg_list ')' EOS
        { $$.name = $3.str; $$.args = $5; $$.result_type = $1;
          $$.result_name = NULL; $$.is_recursive = false; }
    | type_spec KW_FUNCTION_TOK name '(' ')' KW_RESULT_TOK '(' name ')' EOS
        { $$.name = $3.str; $$.args = ast_list_new(); $$.result_type = $1;
          $$.result_name = $8.str; $$.is_recursive = false; }
    | type_spec KW_FUNCTION_TOK name '(' dummy_arg_list ')'
      KW_RESULT_TOK '(' name ')' EOS
        { $$.name = $3.str; $$.args = $5; $$.result_type = $1;
          $$.result_name = $9.str; $$.is_recursive = false; }
    | KW_RECURSIVE_TOK KW_FUNCTION_TOK name '(' ')' EOS
        { $$.name = $3.str; $$.args = ast_list_new(); $$.result_type = NULL;
          $$.result_name = NULL; $$.is_recursive = true; }
    | KW_RECURSIVE_TOK KW_FUNCTION_TOK name '(' dummy_arg_list ')' EOS
        { $$.name = $3.str; $$.args = $5; $$.result_type = NULL;
          $$.result_name = NULL; $$.is_recursive = true; }
    | KW_RECURSIVE_TOK KW_FUNCTION_TOK name '(' ')'
      KW_RESULT_TOK '(' name ')' EOS
        { $$.name = $3.str; $$.args = ast_list_new(); $$.result_type = NULL;
          $$.result_name = $8.str; $$.is_recursive = true; }
    | KW_RECURSIVE_TOK KW_FUNCTION_TOK name '(' dummy_arg_list ')'
      KW_RESULT_TOK '(' name ')' EOS
        { $$.name = $3.str; $$.args = $5; $$.result_type = NULL;
          $$.result_name = $9.str; $$.is_recursive = true; }
    | KW_RECURSIVE_TOK type_spec KW_FUNCTION_TOK name '(' ')' EOS
        { $$.name = $4.str; $$.args = ast_list_new(); $$.result_type = $2;
          $$.result_name = NULL; $$.is_recursive = true; }
    | KW_RECURSIVE_TOK type_spec KW_FUNCTION_TOK name '(' dummy_arg_list ')' EOS
        { $$.name = $4.str; $$.args = $6; $$.result_type = $2;
          $$.result_name = NULL; $$.is_recursive = true; }
    | KW_RECURSIVE_TOK type_spec KW_FUNCTION_TOK name '(' ')'
      KW_RESULT_TOK '(' name ')' EOS
        { $$.name = $4.str; $$.args = ast_list_new(); $$.result_type = $2;
          $$.result_name = $9.str; $$.is_recursive = true; }
    | KW_RECURSIVE_TOK type_spec KW_FUNCTION_TOK name '(' dummy_arg_list ')'
      KW_RESULT_TOK '(' name ')' EOS
        { $$.name = $4.str; $$.args = $6; $$.result_type = $2;
          $$.result_name = $10.str; $$.is_recursive = true; }
    | type_spec KW_RECURSIVE_TOK KW_FUNCTION_TOK name '(' ')' EOS
        { $$.name = $4.str; $$.args = ast_list_new(); $$.result_type = $1;
          $$.result_name = NULL; $$.is_recursive = true; }
    | type_spec KW_RECURSIVE_TOK KW_FUNCTION_TOK name '(' dummy_arg_list ')' EOS
        { $$.name = $4.str; $$.args = $6; $$.result_type = $1;
          $$.result_name = NULL; $$.is_recursive = true; }
    | type_spec KW_RECURSIVE_TOK KW_FUNCTION_TOK name '(' ')'
      KW_RESULT_TOK '(' name ')' EOS
        { $$.name = $4.str; $$.args = ast_list_new(); $$.result_type = $1;
          $$.result_name = $9.str; $$.is_recursive = true; }
    | type_spec KW_RECURSIVE_TOK KW_FUNCTION_TOK name '(' dummy_arg_list ')'
      KW_RESULT_TOK '(' name ')' EOS
        { $$.name = $4.str; $$.args = $6; $$.result_type = $1;
          $$.result_name = $10.str; $$.is_recursive = true; }
    ;

end_function_stmt
    : KW_END_TOK EOS
    | KW_END_TOK KW_FUNCTION_TOK EOS
    | KW_END_TOK KW_FUNCTION_TOK name EOS
    ;

/* Module (ISO F90 R1104): specification part only (no top-level exec stmts) */
module
    : module_stmt module_spec_list end_module_stmt
        {
            AstNode *spec = $2 ? ast_spec_part($2) : NULL;
            $$ = ast_module($1->data.name.id, spec, NULL);
            ast_free($1);
        }
    | module_stmt module_spec_list contains_part end_module_stmt
        {
            AstNode *spec = $2 ? ast_spec_part($2) : NULL;
            AstList *subs = $3->data.contains.subprograms;
            $3->data.contains.subprograms = NULL;
            ast_free($3);
            $$ = ast_module($1->data.name.id, spec, subs);
            ast_free($1);
        }
    ;

module_stmt
    : KW_MODULE_TOK name EOS
        { $$ = ast_name($2.str); }
    ;

module_spec_list
    : /* empty */               { $$ = NULL; }
    | module_spec_list body_spec_stmt
        {
            $$ = $1 ? $1 : ast_list_new();
            ast_list_append($$, $2);
        }
    ;

end_module_stmt
    : KW_END_TOK EOS
    | KW_END_TOK KW_MODULE_TOK EOS
    | KW_END_TOK KW_MODULE_TOK name EOS
    ;

contains_part
    : KW_CONTAINS_TOK EOS internal_subprogram_list
        { $$ = ast_contains($3); }
    ;

internal_subprogram_list
    : internal_subprogram
        { $$ = ast_list_single($1); }
    | internal_subprogram_list internal_subprogram
        { ast_list_append($1, $2); $$ = $1; }
    ;

internal_subprogram
    : subroutine_subprogram     { $$ = $1; }
    | function_subprogram       { $$ = $1; }
    ;

/* =========================================================================
 * USE & INTERFACE (ISO F90 R1107, R1201)
 * ========================================================================= */

use_stmt
    : KW_USE_TOK name EOS
        { $$ = ast_use_stmt($2.str, false, NULL); }
    | KW_USE_TOK name ',' rename_list EOS
        { $$ = ast_use_stmt($2.str, false, $4); }
    | KW_USE_TOK name ',' KW_ONLY_TOK ':' EOS
        { $$ = ast_use_stmt($2.str, true, NULL); }
    | KW_USE_TOK name ',' KW_ONLY_TOK ':' only_list EOS
        { $$ = ast_use_stmt($2.str, true, $6); }
    ;

rename_list
    : rename                    { $$ = ast_list_single($1); }
    | rename_list ',' rename    { ast_list_append($1, $3); $$ = $1; }
    ;

rename
    : name ARROW name           { $$ = ast_rename($1.str, $3.str); }
    ;

only_list
    : only                      { $$ = ast_list_single($1); }
    | only_list ',' only        { ast_list_append($1, $3); $$ = $1; }
    ;

only
    : generic_spec              { $$ = $1; }
    | name ARROW name           { $$ = ast_rename($1.str, $3.str); }
    ;

generic_spec
    : name
        { $$ = ast_generic_spec(GENERIC_NAME, $1.str); }
    | KW_OPERATOR_TOK '(' defined_operator ')'
        { $$ = $3; }
    | KW_ASSIGNMENT_TOK '(' '=' ')'
        { $$ = ast_generic_spec(GENERIC_ASSIGNMENT, NULL); }
    ;

defined_operator
    : '+'        { $$ = ast_generic_spec(GENERIC_OPERATOR, "+"); }
    | '-'        { $$ = ast_generic_spec(GENERIC_OPERATOR, "-"); }
    | '*'        { $$ = ast_generic_spec(GENERIC_OPERATOR, "*"); }
    | '/'        { $$ = ast_generic_spec(GENERIC_OPERATOR, "/"); }
    | STARSTAR   { $$ = ast_generic_spec(GENERIC_OPERATOR, "**"); }
    | SLASHSLASH { $$ = ast_generic_spec(GENERIC_OPERATOR, "//"); }
    | OP_EQ      { $$ = ast_generic_spec(GENERIC_OPERATOR, ".EQ."); }
    | OP_NE      { $$ = ast_generic_spec(GENERIC_OPERATOR, ".NE."); }
    | OP_LT      { $$ = ast_generic_spec(GENERIC_OPERATOR, ".LT."); }
    | OP_LE      { $$ = ast_generic_spec(GENERIC_OPERATOR, ".LE."); }
    | OP_GT      { $$ = ast_generic_spec(GENERIC_OPERATOR, ".GT."); }
    | OP_GE      { $$ = ast_generic_spec(GENERIC_OPERATOR, ".GE."); }
    | EQEQ       { $$ = ast_generic_spec(GENERIC_OPERATOR, "=="); }
    | SLASHEQ    { $$ = ast_generic_spec(GENERIC_OPERATOR, "/="); }
    | '<'        { $$ = ast_generic_spec(GENERIC_OPERATOR, "<"); }
    | LTEQ       { $$ = ast_generic_spec(GENERIC_OPERATOR, "<="); }
    | '>'        { $$ = ast_generic_spec(GENERIC_OPERATOR, ">"); }
    | GTEQ       { $$ = ast_generic_spec(GENERIC_OPERATOR, ">="); }
    | OP_AND     { $$ = ast_generic_spec(GENERIC_OPERATOR, ".AND."); }
    | OP_OR      { $$ = ast_generic_spec(GENERIC_OPERATOR, ".OR."); }
    | OP_NOT     { $$ = ast_generic_spec(GENERIC_OPERATOR, ".NOT."); }
    | OP_EQV     { $$ = ast_generic_spec(GENERIC_OPERATOR, ".EQV."); }
    | OP_NEQV    { $$ = ast_generic_spec(GENERIC_OPERATOR, ".NEQV."); }
    | DEFINED_OP { $$ = ast_generic_spec(GENERIC_OPERATOR, $1); }
    ;

interface_block
    : interface_stmt interface_body end_interface_stmt
        { $$ = ast_interface_block($1, $2); }
    | interface_stmt end_interface_stmt
        { $$ = ast_interface_block($1, NULL); }
    ;

interface_stmt
    : KW_INTERFACE_TOK EOS                  { $$ = NULL; }
    | KW_INTERFACE_TOK generic_spec EOS     { $$ = $2; }
    ;

interface_body
    : interface_spec                        { $$ = ast_list_single($1); }
    | interface_body interface_spec
        { ast_list_append($1, $2); $$ = $1; }
    ;

interface_spec
    : function_subprogram                   { $$ = $1; }
    | subroutine_subprogram                 { $$ = $1; }
    | module_procedure_stmt                 { $$ = $1; }
    ;

module_procedure_stmt
    : KW_MODULE_TOK KW_PROCEDURE_TOK name_list EOS
        { $$ = ast_procedure_stmt($3); }
    | KW_PROCEDURE_TOK name_list EOS
        { $$ = ast_procedure_stmt($2); }
    ;

name_list
    : name
        { $$ = ast_list_single(ast_name($1.str)); }
    | name_list ',' name
        { ast_list_append($1, ast_name($3.str)); $$ = $1; }
    ;

end_interface_stmt
    : KW_END_TOK KW_INTERFACE_TOK EOS
    | KW_END_TOK KW_INTERFACE_TOK generic_spec EOS
        { ast_free($3); }
    ;

/* =========================================================================
 * Program Body & Statement Categories (ISO F90 R204-R216)
 * ========================================================================= */

body_spec_stmt
    : type_declaration_stmt     { $$ = $1; }
    | implicit_stmt             { $$ = $1; }
    | parameter_stmt            { $$ = $1; }
    | use_stmt                  { $$ = $1; }
    | derived_type_def          { $$ = $1; }
    | data_stmt                 { $$ = $1; }
    | common_stmt               { $$ = $1; }
    | equivalence_stmt          { $$ = $1; }
    | namelist_stmt             { $$ = $1; }
    | save_stmt                 { $$ = $1; }
    | external_stmt             { $$ = $1; }
    | intrinsic_stmt            { $$ = $1; }
    | access_stmt               { $$ = $1; }
    | dimension_stmt            { $$ = $1; }
    | attr_stmt                 { $$ = $1; }
    | interface_block           { $$ = $1; }
    | include_stmt              { $$ = $1; }
    ;

body_exec_stmt
    : executable_stmt           { $$ = $1; }
    | entry_stmt                { $$ = $1; }
    ;

program_body
    : /* empty */
        { $$.spec = NULL; $$.exec = NULL; }
    | program_body body_spec_stmt
        {
            $$.spec = $1.spec ? $1.spec : ast_list_new();
            ast_list_append($$.spec, $2);
            $$.exec = $1.exec;
        }
    | program_body body_exec_stmt
        {
            $$.spec = $1.spec;
            $$.exec = $1.exec ? $1.exec : ast_list_new();
            ast_list_append($$.exec, $2);
        }
    ;

/* =========================================================================
 * Specification Statements (ISO F90 section 5)
 * ========================================================================= */

specification_part
    : /* empty */               { $$ = ast_spec_part(ast_list_new()); }
    | spec_stmt_list            { $$ = ast_spec_part($1); }
    ;

spec_stmt_list
    : body_spec_stmt            { $$ = ast_list_single($1); }
    | spec_stmt_list body_spec_stmt
        { ast_list_append($1, $2); $$ = $1; }
    ;

implicit_stmt
    : KW_IMPLICIT_TOK KW_NONE_TOK EOS
        { $$ = ast_implicit_none(); }
    | KW_IMPLICIT_TOK implicit_spec_list EOS
        { $$ = ast_stmt_list($2); }
    ;

implicit_spec_list
    : implicit_spec             { $$ = ast_list_single($1); }
    | implicit_spec_list ',' implicit_spec
        { ast_list_append($1, $3); $$ = $1; }
    ;

implicit_spec
    : implicit_type_name '(' letter_spec_list ')'
        { $$ = ast_implicit_stmt($1, $3); }
    | implicit_type_name '*' INT_LIT '(' letter_spec_list ')'
        { $$ = ast_implicit_stmt($1, $5); }
    | implicit_type_name '(' KW_KIND_TOK '=' expr ')' '(' letter_spec_list ')'
        { ast_free($5); $$ = ast_implicit_stmt($1, $8); }
    ;

implicit_type_name
    : KW_INTEGER_TOK
        { $$ = ast_intrinsic_type(TYPE_INTEGER, NULL, NULL); }
    | KW_REAL_TOK
        { $$ = ast_intrinsic_type(TYPE_REAL, NULL, NULL); }
    | KW_DOUBLE_TOK KW_PRECISION_TOK
        { $$ = ast_intrinsic_type(TYPE_DOUBLE, NULL, NULL); }
    | KW_COMPLEX_TOK
        { $$ = ast_intrinsic_type(TYPE_COMPLEX, NULL, NULL); }
    | KW_CHARACTER_TOK
        { $$ = ast_intrinsic_type(TYPE_CHARACTER, NULL, NULL); }
    | KW_LOGICAL_TOK
        { $$ = ast_intrinsic_type(TYPE_LOGICAL, NULL, NULL); }
    | KW_TYPE_TOK '(' name ')'
        { $$ = ast_derived_type_spec($3.str); }
    ;

letter_spec_list
    : name
        { $$ = ast_list_single(ast_name($1.str)); }
    | name '-' name
        {
            AstList *l = ast_list_single(ast_name($1.str));
            ast_list_append(l, ast_name($3.str));
            $$ = l;
        }
    | letter_spec_list ',' name
        { ast_list_append($1, ast_name($3.str)); $$ = $1; }
    | letter_spec_list ',' name '-' name
        {
            ast_list_append($1, ast_name($3.str));
            ast_list_append($1, ast_name($5.str));
            $$ = $1;
        }
    ;

parameter_stmt
    : KW_PARAMETER_TOK '(' parameter_def_list ')' EOS
        { $$ = ast_parameter_stmt($3); }
    ;

parameter_def_list
    : parameter_def             { $$ = ast_list_single($1); }
    | parameter_def_list ',' parameter_def
        { ast_list_append($1, $3); $$ = $1; }
    ;

parameter_def
    : name '=' expr             { $$ = ast_entity_decl($1.str, NULL, NULL, $3); }
    ;

/* Type declarations (ISO F90 R501-R504) */
type_declaration_stmt
    : type_spec COLONCOLON entity_decl_list EOS
        { $$ = ast_type_decl($1, NULL, $3); }
    | type_spec ',' attr_spec_list COLONCOLON entity_decl_list EOS
        { $$ = ast_type_decl($1, $3, $5); }
    | type_spec entity_decl_list EOS
        { $$ = ast_type_decl($1, NULL, $2); }
    ;

type_spec
    : intrinsic_type_spec       { $$ = $1; }
    | KW_TYPE_TOK '(' name ')'  { $$ = ast_derived_type_spec($3.str); }
    ;

intrinsic_type_spec
    : KW_INTEGER_TOK
        { $$ = ast_intrinsic_type(TYPE_INTEGER, NULL, NULL); }
    | KW_INTEGER_TOK kind_selector
        { $$ = ast_intrinsic_type(TYPE_INTEGER, $2, NULL); }
    | KW_REAL_TOK
        { $$ = ast_intrinsic_type(TYPE_REAL, NULL, NULL); }
    | KW_REAL_TOK kind_selector
        { $$ = ast_intrinsic_type(TYPE_REAL, $2, NULL); }
    | KW_DOUBLE_TOK KW_PRECISION_TOK
        { $$ = ast_intrinsic_type(TYPE_DOUBLE, NULL, NULL); }
    | KW_COMPLEX_TOK
        { $$ = ast_intrinsic_type(TYPE_COMPLEX, NULL, NULL); }
    | KW_COMPLEX_TOK kind_selector
        { $$ = ast_intrinsic_type(TYPE_COMPLEX, $2, NULL); }
    | KW_CHARACTER_TOK
        { $$ = ast_intrinsic_type(TYPE_CHARACTER, NULL, NULL); }
    | KW_CHARACTER_TOK char_selector
        { $$ = ast_intrinsic_type(TYPE_CHARACTER, NULL, $2); }
    | KW_LOGICAL_TOK
        { $$ = ast_intrinsic_type(TYPE_LOGICAL, NULL, NULL); }
    | KW_LOGICAL_TOK kind_selector
        { $$ = ast_intrinsic_type(TYPE_LOGICAL, $2, NULL); }
    ;

kind_selector
    : '(' expr ')'
        { $$ = ast_kind_selector($2); }
    | '(' KW_KIND_TOK '=' expr ')'
        { $$ = ast_kind_selector($4); }
    | '*' INT_LIT
        { $$ = ast_kind_selector(ast_int($2)); }
    ;

char_selector
    : '(' expr ')'
        { $$ = ast_char_selector($2, NULL); }
    | '(' '*' ')'
        { $$ = ast_char_selector(NULL, NULL); }
    | '(' expr ',' expr ')'
        { $$ = ast_char_selector($2, $4); }
    | '(' KW_LEN_TOK '=' expr ')'
        { $$ = ast_char_selector($4, NULL); }
    | '(' KW_LEN_TOK '=' '*' ')'
        { $$ = ast_char_selector(NULL, NULL); }
    | '(' KW_KIND_TOK '=' expr ')'
        { $$ = ast_char_selector(NULL, $4); }
    | '(' KW_LEN_TOK '=' expr ',' KW_KIND_TOK '=' expr ')'
        { $$ = ast_char_selector($4, $8); }
    | '(' KW_LEN_TOK '=' '*' ',' KW_KIND_TOK '=' expr ')'
        { $$ = ast_char_selector(NULL, $8); }
    | '(' KW_KIND_TOK '=' expr ',' KW_LEN_TOK '=' expr ')'
        { $$ = ast_char_selector($8, $4); }
    | '(' KW_KIND_TOK '=' expr ',' KW_LEN_TOK '=' '*' ')'
        { $$ = ast_char_selector(NULL, $4); }
    | '*' INT_LIT
        { $$ = ast_char_selector(ast_int($2), NULL); }
    | '*' '(' expr ')'
        { $$ = ast_char_selector($3, NULL); }
    | '*' '(' '*' ')'
        { $$ = ast_char_selector(NULL, NULL); }
    ;

attr_spec_list
    : attr_spec                 { $$ = ast_list_single($1); }
    | attr_spec_list ',' attr_spec
        { ast_list_append($1, $3); $$ = $1; }
    ;

attr_spec
    : KW_PARAMETER_TOK          { $$ = ast_attr_spec(ATTR_PARAMETER, NULL); }
    | KW_ALLOCATABLE_TOK        { $$ = ast_attr_spec(ATTR_ALLOCATABLE, NULL); }
    | KW_POINTER_TOK            { $$ = ast_attr_spec(ATTR_POINTER, NULL); }
    | KW_TARGET_TOK             { $$ = ast_attr_spec(ATTR_TARGET, NULL); }
    | KW_SAVE_TOK               { $$ = ast_attr_spec(ATTR_SAVE, NULL); }
    | KW_PUBLIC_TOK             { $$ = ast_attr_spec(ATTR_PUBLIC, NULL); }
    | KW_PRIVATE_TOK            { $$ = ast_attr_spec(ATTR_PRIVATE, NULL); }
    | KW_EXTERNAL_TOK           { $$ = ast_attr_spec(ATTR_EXTERNAL, NULL); }
    | KW_INTRINSIC_TOK          { $$ = ast_attr_spec(ATTR_INTRINSIC, NULL); }
    | KW_OPTIONAL_TOK           { $$ = ast_attr_spec(ATTR_OPTIONAL, NULL); }
    | KW_INTENT_TOK '(' KW_IN_TOK ')'
        { $$ = ast_attr_spec(ATTR_INTENT_IN, NULL); }
    | KW_INTENT_TOK '(' KW_OUT_TOK ')'
        { $$ = ast_attr_spec(ATTR_INTENT_OUT, NULL); }
    | KW_INTENT_TOK '(' KW_INOUT_TOK ')'
        { $$ = ast_attr_spec(ATTR_INTENT_INOUT, NULL); }
    | KW_INTENT_TOK '(' KW_IN_TOK KW_OUT_TOK ')'
        { $$ = ast_attr_spec(ATTR_INTENT_INOUT, NULL); }
    | KW_DIMENSION_TOK '(' section_subscript_list ')'
        { $$ = ast_attr_spec(ATTR_DIMENSION, ast_array_spec($3)); }
    ;

/* Standalone attribute statements (ISO F90 R519-R528) */
attr_stmt
    : KW_INTENT_TOK '(' KW_IN_TOK ')' name_list EOS
        { $$ = ast_type_decl(NULL, ast_list_single(ast_attr_spec(ATTR_INTENT_IN, NULL)), $5); }
    | KW_INTENT_TOK '(' KW_IN_TOK ')' COLONCOLON name_list EOS
        { $$ = ast_type_decl(NULL, ast_list_single(ast_attr_spec(ATTR_INTENT_IN, NULL)), $6); }
    | KW_INTENT_TOK '(' KW_OUT_TOK ')' name_list EOS
        { $$ = ast_type_decl(NULL, ast_list_single(ast_attr_spec(ATTR_INTENT_OUT, NULL)), $5); }
    | KW_INTENT_TOK '(' KW_OUT_TOK ')' COLONCOLON name_list EOS
        { $$ = ast_type_decl(NULL, ast_list_single(ast_attr_spec(ATTR_INTENT_OUT, NULL)), $6); }
    | KW_INTENT_TOK '(' KW_INOUT_TOK ')' name_list EOS
        { $$ = ast_type_decl(NULL, ast_list_single(ast_attr_spec(ATTR_INTENT_INOUT, NULL)), $5); }
    | KW_INTENT_TOK '(' KW_INOUT_TOK ')' COLONCOLON name_list EOS
        { $$ = ast_type_decl(NULL, ast_list_single(ast_attr_spec(ATTR_INTENT_INOUT, NULL)), $6); }
    | KW_OPTIONAL_TOK name_list EOS
        { $$ = ast_type_decl(NULL, ast_list_single(ast_attr_spec(ATTR_OPTIONAL, NULL)), $2); }
    | KW_OPTIONAL_TOK COLONCOLON name_list EOS
        { $$ = ast_type_decl(NULL, ast_list_single(ast_attr_spec(ATTR_OPTIONAL, NULL)), $3); }
    | KW_ALLOCATABLE_TOK entity_decl_list EOS
        { $$ = ast_type_decl(NULL, ast_list_single(ast_attr_spec(ATTR_ALLOCATABLE, NULL)), $2); }
    | KW_ALLOCATABLE_TOK COLONCOLON entity_decl_list EOS
        { $$ = ast_type_decl(NULL, ast_list_single(ast_attr_spec(ATTR_ALLOCATABLE, NULL)), $3); }
    | KW_POINTER_TOK entity_decl_list EOS
        { $$ = ast_type_decl(NULL, ast_list_single(ast_attr_spec(ATTR_POINTER, NULL)), $2); }
    | KW_POINTER_TOK COLONCOLON entity_decl_list EOS
        { $$ = ast_type_decl(NULL, ast_list_single(ast_attr_spec(ATTR_POINTER, NULL)), $3); }
    | KW_TARGET_TOK entity_decl_list EOS
        { $$ = ast_type_decl(NULL, ast_list_single(ast_attr_spec(ATTR_TARGET, NULL)), $2); }
    | KW_TARGET_TOK COLONCOLON entity_decl_list EOS
        { $$ = ast_type_decl(NULL, ast_list_single(ast_attr_spec(ATTR_TARGET, NULL)), $3); }
    ;

entity_decl_list
    : entity_decl               { $$ = ast_list_single($1); }
    | entity_decl_list ',' entity_decl
        { ast_list_append($1, $3); $$ = $1; }
    ;

entity_decl
    : decl_name
        { $$ = ast_entity_decl($1.str, NULL, NULL, NULL); }
    | decl_name '*' INT_LIT
        { $$ = ast_entity_decl($1.str, NULL, ast_int($3), NULL); }
    | decl_name '*' '(' '*' ')'
        { $$ = ast_entity_decl($1.str, NULL, ast_name("*"), NULL); }
    | decl_name '(' section_subscript_list ')'
        { $$ = ast_entity_decl($1.str, ast_array_spec($3), NULL, NULL); }
    | decl_name '=' expr
        { $$ = ast_entity_decl($1.str, NULL, NULL, $3); }
    | decl_name '*' INT_LIT '=' expr
        { $$ = ast_entity_decl($1.str, NULL, ast_int($3), $5); }
    | decl_name '(' section_subscript_list ')' '=' expr
        { $$ = ast_entity_decl($1.str, ast_array_spec($3), NULL, $6); }
    | decl_name ARROW expr
        { $$ = ast_entity_decl($1.str, NULL, NULL, $3); }
    ;

/* =========================================================================
 * Execution Part & Action Statements (ISO F90 R208-R216)
 * Unified so construct bodies (IF, DO, SELECT CASE) accept all executable
 * statements (including I/O, GOTO, ALLOCATE, nested constructs, and empty).
 * ========================================================================= */

execution_part
    : /* empty */               { $$ = ast_exec_part(ast_list_new()); }
    | exec_stmt_list            { $$ = ast_exec_part($1); }
    ;

exec_stmt_list
    : executable_stmt           { $$ = ast_list_single($1); }
    | exec_stmt_list executable_stmt
        { ast_list_append($1, $2); $$ = $1; }
    ;

executable_stmt
    : action_stmt               { $$ = $1; }
    | if_construct              { $$ = $1; }
    | do_construct              { $$ = $1; }
    | select_case_construct     { $$ = $1; }
    | where_construct           { $$ = $1; }
    | labeled_stmt              { $$ = $1; }
    | labeled_do_stmt           { $$ = $1; }
    | format_stmt               { $$ = $1; }
    ;

action_stmt
    : assignment_stmt           { $$ = $1; }
    | pointer_assignment_stmt   { $$ = $1; }
    | if_stmt                   { $$ = $1; }
    | where_stmt                { $$ = $1; }
    | print_stmt                { $$ = $1; }
    | call_stmt                 { $$ = $1; }
    | read_stmt                 { $$ = $1; }
    | write_stmt                { $$ = $1; }
    | open_stmt                 { $$ = $1; }
    | close_stmt                { $$ = $1; }
    | inquire_stmt              { $$ = $1; }
    | backspace_stmt            { $$ = $1; }
    | rewind_stmt               { $$ = $1; }
    | endfile_stmt              { $$ = $1; }
    | goto_stmt                 { $$ = $1; }
    | computed_goto_stmt        { $$ = $1; }
    | arithmetic_if_stmt        { $$ = $1; }
    | pause_stmt                { $$ = $1; }
    | assign_stmt               { $$ = $1; }
    | assigned_goto_stmt        { $$ = $1; }
    | allocate_stmt             { $$ = $1; }
    | deallocate_stmt           { $$ = $1; }
    | nullify_stmt              { $$ = $1; }
    | KW_CONTINUE_TOK EOS       { $$ = ast_continue_stmt(); }
    | KW_CYCLE_TOK EOS          { $$ = ast_cycle_stmt(NULL); }
    | KW_CYCLE_TOK name EOS     { $$ = ast_cycle_stmt($2.str); }
    | KW_EXIT_TOK EOS           { $$ = ast_exit_stmt(NULL); }
    | KW_EXIT_TOK name EOS      { $$ = ast_exit_stmt($2.str); }
    | KW_RETURN_TOK EOS         { $$ = ast_return_stmt(NULL); }
    | KW_RETURN_TOK expr EOS    { $$ = ast_return_stmt($2); }
    | KW_STOP_TOK EOS           { $$ = ast_stop_stmt(NULL); }
    | KW_STOP_TOK expr EOS      { $$ = ast_stop_stmt($2); }
    ;

assignment_stmt
    : lhs_designator '=' expr EOS
        { $$ = ast_assignment($1, $3); }
    ;

pointer_assignment_stmt
    : lhs_designator ARROW expr EOS
        { $$ = ast_pointer_assignment($1, $3); }
    ;

if_stmt
    : KW_IF_TOK '(' expr ')' action_stmt
        { $$ = ast_if_stmt($3, $5); }
    ;

print_stmt
    : KW_PRINT_TOK '*' EOS
        { $$ = ast_print_stmt(NULL, NULL); }
    | KW_PRINT_TOK '*' ',' io_item_list EOS
        { $$ = ast_print_stmt(NULL, $4); }
    | KW_PRINT_TOK expr EOS
        { $$ = ast_print_stmt($2, NULL); }
    | KW_PRINT_TOK expr ',' io_item_list EOS
        { $$ = ast_print_stmt($2, $4); }
    ;

call_stmt
    : KW_CALL_TOK name EOS
        { $$ = ast_call_stmt($2.str, NULL); }
    | KW_CALL_TOK name '(' ')' EOS
        { $$ = ast_call_stmt($2.str, ast_list_new()); }
    | KW_CALL_TOK name '(' actual_arg_list ')' EOS
        { $$ = ast_call_stmt($2.str, $4); }
    ;

/* =========================================================================
 * Control Constructs (ISO F90 section 8)
 * ========================================================================= */

if_construct
    : if_then_stmt execution_part end_if_stmt
        { $$ = ast_if_construct(NULL, $1, $2, NULL, NULL); }
    | if_then_stmt execution_part else_stmt execution_part end_if_stmt
        { $$ = ast_if_construct(NULL, $1, $2, NULL, $4); }
    | if_then_stmt execution_part else_if_list end_if_stmt
        { $$ = ast_if_construct(NULL, $1, $2, $3, NULL); }
    | if_then_stmt execution_part else_if_list else_stmt execution_part
      end_if_stmt
        { $$ = ast_if_construct(NULL, $1, $2, $3, $5); }
    | name ':' if_then_stmt execution_part end_if_stmt
        { $$ = ast_if_construct($1.str, $3, $4, NULL, NULL); }
    | name ':' if_then_stmt execution_part else_stmt execution_part end_if_stmt
        { $$ = ast_if_construct($1.str, $3, $4, NULL, $6); }
    | name ':' if_then_stmt execution_part else_if_list end_if_stmt
        { $$ = ast_if_construct($1.str, $3, $4, $5, NULL); }
    | name ':' if_then_stmt execution_part else_if_list else_stmt
      execution_part end_if_stmt
        { $$ = ast_if_construct($1.str, $3, $4, $5, $7); }
    ;

if_then_stmt
    : KW_IF_TOK '(' expr ')' KW_THEN_TOK EOS
        { $$ = $3; }
    ;

else_if_list
    : else_if_stmt execution_part
        { $$ = ast_list_single(ast_else_if_block($1, $2)); }
    | else_if_list else_if_stmt execution_part
        { ast_list_append($1, ast_else_if_block($2, $3)); $$ = $1; }
    ;

else_if_stmt
    : KW_ELSE_TOK KW_IF_TOK '(' expr ')' KW_THEN_TOK EOS
        { $$ = $4; }
    | KW_ELSEIF_TOK '(' expr ')' KW_THEN_TOK EOS
        { $$ = $3; }
    ;

else_stmt
    : KW_ELSE_TOK EOS
    ;

end_if_stmt
    : KW_END_TOK KW_IF_TOK EOS
    | KW_ENDIF_TOK EOS
    | KW_END_TOK KW_IF_TOK name EOS
    | KW_ENDIF_TOK name EOS
    ;

do_construct
    : do_stmt execution_part end_do_stmt
        { $$ = ast_do_construct(NULL, $1, $2); }
    | name ':' do_stmt execution_part end_do_stmt
        { $$ = ast_do_construct($1.str, $3, $4); }
    ;

do_stmt
    : KW_DO_TOK EOS
        { $$ = NULL; }
    | KW_DO_TOK name '=' expr ',' expr EOS
        { $$ = ast_do_control($2.str, $4, $6, NULL); }
    | KW_DO_TOK name '=' expr ',' expr ',' expr EOS
        { $$ = ast_do_control($2.str, $4, $6, $8); }
    | KW_DO_TOK KW_WHILE_TOK '(' expr ')' EOS
        { $$ = ast_do_while($4); }
    ;

end_do_stmt
    : KW_END_TOK KW_DO_TOK EOS
    | KW_ENDDO_TOK EOS
    | KW_END_TOK KW_DO_TOK name EOS
    | KW_ENDDO_TOK name EOS
    ;

labeled_do_stmt
    : KW_DO_TOK INT_LIT name '=' expr ',' expr EOS
        { $$ = ast_do_control($3.str, $5, $7, NULL); }
    | KW_DO_TOK INT_LIT name '=' expr ',' expr ',' expr EOS
        { $$ = ast_do_control($3.str, $5, $7, $9); }
    | KW_DO_TOK INT_LIT ',' name '=' expr ',' expr EOS
        { $$ = ast_do_control($4.str, $6, $8, NULL); }
    | KW_DO_TOK INT_LIT ',' name '=' expr ',' expr ',' expr EOS
        { $$ = ast_do_control($4.str, $6, $8, $10); }
    ;

/* =========================================================================
 * Expressions (ISO F90 section 7.2)
 * Precedence (lowest to highest):
 *   defined binary < .EQV./.NEQV. < .OR. < .AND. < .NOT. <
 *   relational (non-assoc) < // < unary/binary +/- < * / < ** < defined unary
 * ========================================================================= */

expr
    : equiv_expr                { $$ = $1; }
    | expr DEFINED_OP equiv_expr
        { $$ = ast_binop_defined($2, $1, $3); }
    ;

equiv_expr
    : or_expr                   { $$ = $1; }
    | equiv_expr OP_EQV or_expr { $$ = ast_binop(FOP_EQV, $1, $3); }
    | equiv_expr OP_NEQV or_expr
        { $$ = ast_binop(FOP_NEQV, $1, $3); }
    ;

or_expr
    : and_expr                  { $$ = $1; }
    | or_expr OP_OR and_expr    { $$ = ast_binop(FOP_OR, $1, $3); }
    ;

and_expr
    : not_expr                  { $$ = $1; }
    | and_expr OP_AND not_expr  { $$ = ast_binop(FOP_AND, $1, $3); }
    ;

not_expr
    : rel_expr                  { $$ = $1; }
    | OP_NOT not_expr           { $$ = ast_unaryop(FOP_NOT, $2); }
    ;

/* Non-associative relational operators (ISO F90 R714) */
rel_expr
    : concat_expr               { $$ = $1; }
    | concat_expr OP_EQ concat_expr   { $$ = ast_binop(FOP_EQ, $1, $3); }
    | concat_expr OP_NE concat_expr   { $$ = ast_binop(FOP_NE, $1, $3); }
    | concat_expr OP_LT concat_expr   { $$ = ast_binop(FOP_LT, $1, $3); }
    | concat_expr OP_LE concat_expr   { $$ = ast_binop(FOP_LE, $1, $3); }
    | concat_expr OP_GT concat_expr   { $$ = ast_binop(FOP_GT, $1, $3); }
    | concat_expr OP_GE concat_expr   { $$ = ast_binop(FOP_GE, $1, $3); }
    | concat_expr EQEQ concat_expr    { $$ = ast_binop(FOP_EQ, $1, $3); }
    | concat_expr SLASHEQ concat_expr { $$ = ast_binop(FOP_NE, $1, $3); }
    | concat_expr '<' concat_expr     { $$ = ast_binop(FOP_LT, $1, $3); }
    | concat_expr '>' concat_expr     { $$ = ast_binop(FOP_GT, $1, $3); }
    | concat_expr LTEQ concat_expr    { $$ = ast_binop(FOP_LE, $1, $3); }
    | concat_expr GTEQ concat_expr    { $$ = ast_binop(FOP_GE, $1, $3); }
    ;

concat_expr
    : add_expr                  { $$ = $1; }
    | concat_expr SLASHSLASH add_expr
        { $$ = ast_binop(FOP_CONCAT, $1, $3); }
    ;

/* Unary +/- sits at additive precedence (ISO F90 R707): -2**2 == -(2**2). */
add_expr
    : mult_expr                 { $$ = $1; }
    | '+' mult_expr             { $$ = ast_unaryop(FOP_POS, $2); }
    | '-' mult_expr             { $$ = ast_unaryop(FOP_NEG, $2); }
    | add_expr '+' mult_expr    { $$ = ast_binop(FOP_ADD, $1, $3); }
    | add_expr '-' mult_expr    { $$ = ast_binop(FOP_SUB, $1, $3); }
    ;

mult_expr
    : power_expr                { $$ = $1; }
    | mult_expr '*' power_expr  { $$ = ast_binop(FOP_MUL, $1, $3); }
    | mult_expr '/' power_expr  { $$ = ast_binop(FOP_DIV, $1, $3); }
    ;

/* Right-associative ** with optional unary sign on RHS (2**-3 == 2**(-3)). */
power_expr
    : defined_unary_expr        { $$ = $1; }
    | defined_unary_expr STARSTAR power_expr
        { $$ = ast_binop(FOP_POWER, $1, $3); }
    | defined_unary_expr STARSTAR '+' power_expr
        { $$ = ast_binop(FOP_POWER, $1, ast_unaryop(FOP_POS, $4)); }
    | defined_unary_expr STARSTAR '-' power_expr
        { $$ = ast_binop(FOP_POWER, $1, ast_unaryop(FOP_NEG, $4)); }
    ;

defined_unary_expr
    : primary                   { $$ = $1; }
    | DEFINED_OP defined_unary_expr
        { $$ = ast_unaryop_defined($1, $2); }
    ;

signed_num
    : INT_LIT                   { $$ = (double)$1; }
    | REAL_LIT                  { $$ = $1; }
    | '+' INT_LIT               { $$ = (double)$2; }
    | '-' INT_LIT               { $$ = -(double)$2; }
    | '+' REAL_LIT              { $$ = $2; }
    | '-' REAL_LIT              { $$ = -$2; }
    ;

/*
 * Left-factored parenthesized primary handles:
 *   - `(expr)`                 -> parenthesized expression
 *   - `(re, im)`               -> complex literal constant (ISO F90 R417)
 *   - `(e1, ..., var=lo,hi[,s])` -> array-constructor or I/O implied-DO
 * with zero shift/reduce or reduce/reduce conflicts.
 */
primary
    : INT_LIT                   { $$ = ast_int($1); }
    | REAL_LIT                  { $$ = ast_real($1); }
    | CHAR_LIT                  { $$ = ast_string($1); }
    | CHAR_LIT '(' section_subscript ')'
        { $$ = ast_designator(ast_string($1), ast_list_single($3)); }
    | BOZ_LIT                   { $$ = ast_boz($1[0], $1 + 2); }
    | OP_TRUE                   { $$ = ast_logical(1); }
    | OP_FALSE                  { $$ = ast_logical(0); }
    | designator                { $$ = $1; }
    | '(' paren_expr_list ')'
        {
            if ($2->count == 1) {
                AstNode *inner = $2->items[0];
                free($2->items);
                free($2);
                $$ = ast_paren_expr(inner);
            } else if ($2->count == 2) {
                double re = ast_const_double($2->items[0]);
                double im = ast_const_double($2->items[1]);
                ast_list_free($2);
                $$ = ast_complex(re, im);
            } else {
                ast_list_free($2);
                yyerror("invalid parenthesized expression list");
                YYERROR;
            }
        }
    | '(' paren_expr_list ',' do_spec ')'
        {
            $$ = ast_implied_do($2,
                                $4->data.do_control.var,
                                $4->data.do_control.start,
                                $4->data.do_control.end,
                                $4->data.do_control.stride);
            $4->data.do_control.start = NULL;
            $4->data.do_control.end = NULL;
            $4->data.do_control.stride = NULL;
            ast_free($4);
        }
    | LPAREN_SLASH paren_expr_list SLASH_RPAREN
        { $$ = ast_array_constructor($2); }
    | LPAREN_SLASH SLASH_RPAREN
        { $$ = ast_array_constructor(ast_list_new()); }
    ;

paren_expr_list
    : expr                      { $$ = ast_list_single($1); }
    | paren_expr_list ',' expr  { ast_list_append($1, $3); $$ = $1; }
    ;

/*
 * Unified designator / function-reference rule (ISO F90 R603, R611, R1210):
 * Covers variables, 0-arg and N-arg function calls, keyword args, array
 * elements/sections, substrings (`s(1:3)`, `a(1)(2:5)`), and `%` members.
 */
designator
    : name                      { $$ = ast_name($1.str); }
    | designator '(' ')'
        { $$ = ast_designator($1, ast_list_new()); }
    | designator '(' arg_or_subscript_list ')'
        { $$ = ast_designator($1, $3); }
    | designator '%' name
        { $$ = ast_member_access($1, $3.str); }
    ;

lhs_designator
    : lhs_name                  { $$ = ast_name($1.str); }
    | lhs_designator '(' ')'
        { $$ = ast_designator($1, ast_list_new()); }
    | lhs_designator '(' arg_or_subscript_list ')'
        { $$ = ast_designator($1, $3); }
    | lhs_designator '%' name
        { $$ = ast_member_access($1, $3.str); }
    ;

arg_or_subscript_list
    : arg_or_subscript          { $$ = ast_list_single($1); }
    | arg_or_subscript_list ',' arg_or_subscript
        { ast_list_append($1, $3); $$ = $1; }
    ;

arg_or_subscript
    : expr                      { $$ = $1; }
    | expr ':' expr             { $$ = ast_section_subscript($1, $3, NULL); }
    | expr ':' expr ':' expr    { $$ = ast_section_subscript($1, $3, $5); }
    | ':' expr                  { $$ = ast_section_subscript(NULL, $2, NULL); }
    | ':' expr ':' expr         { $$ = ast_section_subscript(NULL, $2, $4); }
    | expr ':'                  { $$ = ast_section_subscript($1, NULL, NULL); }
    | expr ':' ':' expr         { $$ = ast_section_subscript($1, NULL, $4); }
    | ':'                       { $$ = ast_section_subscript(NULL, NULL, NULL); }
    | ':' ':' expr              { $$ = ast_section_subscript(NULL, NULL, $3); }
    | name '=' expr             { $$ = ast_actual_arg($1.str, $3); }
    | '*' INT_LIT               { $$ = ast_actual_arg("*", ast_int($2)); }
    | '*'                       { $$ = ast_name("*"); }
    ;

section_subscript_list
    : section_subscript         { $$ = ast_list_single($1); }
    | section_subscript_list ',' section_subscript
        { ast_list_append($1, $3); $$ = $1; }
    ;

section_subscript
    : expr                      { $$ = $1; }
    | expr ':' expr             { $$ = ast_section_subscript($1, $3, NULL); }
    | expr ':' expr ':' expr    { $$ = ast_section_subscript($1, $3, $5); }
    | ':' expr                  { $$ = ast_section_subscript(NULL, $2, NULL); }
    | expr ':'                  { $$ = ast_section_subscript($1, NULL, NULL); }
    | ':'                       { $$ = ast_section_subscript(NULL, NULL, NULL); }
    | '*'                       { $$ = ast_name("*"); }
    ;

actual_arg_list
    : arg_or_subscript_list     { $$ = $1; }
    ;

do_spec
    : name '=' expr ',' expr
        { $$ = ast_do_control($1.str, $3, $5, NULL); }
    | name '=' expr ',' expr ',' expr
        { $$ = ast_do_control($1.str, $3, $5, $7); }
    ;

/* =========================================================================
 * I/O Statements (ISO F90 section 9)
 * ========================================================================= */

read_stmt
    : KW_READ_TOK '(' io_control_list ')' EOS
        { $$ = ast_io_stmt(AST_READ_STMT, $3, NULL); }
    | KW_READ_TOK '(' io_control_list ')' io_item_list EOS
        { $$ = ast_io_stmt(AST_READ_STMT, $3, $5); }
    | KW_READ_TOK '*' EOS
        { $$ = ast_io_stmt(AST_READ_STMT, NULL, NULL); }
    | KW_READ_TOK '*' ',' io_item_list EOS
        { $$ = ast_io_stmt(AST_READ_STMT, NULL, $4); }
    | KW_READ_TOK INT_LIT EOS
        { $$ = ast_io_stmt(AST_READ_STMT, ast_list_single(ast_int($2)), NULL); }
    | KW_READ_TOK INT_LIT ',' io_item_list EOS
        { $$ = ast_io_stmt(AST_READ_STMT, ast_list_single(ast_int($2)), $4); }
    | KW_READ_TOK CHAR_LIT EOS
        { $$ = ast_io_stmt(AST_READ_STMT, ast_list_single(ast_string($2)), NULL); }
    | KW_READ_TOK CHAR_LIT ',' io_item_list EOS
        { $$ = ast_io_stmt(AST_READ_STMT, ast_list_single(ast_string($2)), $4); }
    ;

write_stmt
    : KW_WRITE_TOK '(' io_control_list ')' EOS
        { $$ = ast_io_stmt(AST_WRITE_STMT, $3, NULL); }
    | KW_WRITE_TOK '(' io_control_list ')' io_item_list EOS
        { $$ = ast_io_stmt(AST_WRITE_STMT, $3, $5); }
    ;

open_stmt
    : KW_OPEN_TOK '(' io_control_list ')' EOS
        { $$ = ast_io_stmt(AST_OPEN_STMT, $3, NULL); }
    ;

close_stmt
    : KW_CLOSE_TOK '(' io_control_list ')' EOS
        { $$ = ast_io_stmt(AST_CLOSE_STMT, $3, NULL); }
    ;

inquire_stmt
    : KW_INQUIRE_TOK '(' io_control_list ')' EOS
        { $$ = ast_io_stmt(AST_INQUIRE_STMT, $3, NULL); }
    | KW_INQUIRE_TOK '(' io_control_list ')' io_item_list EOS
        { $$ = ast_io_stmt(AST_INQUIRE_STMT, $3, $5); }
    ;

unit_expr
    : INT_LIT                   { $$ = ast_int($1); }
    | designator                { $$ = $1; }
    ;

backspace_stmt
    : KW_BACKSPACE_TOK unit_expr EOS
        { $$ = ast_io_stmt(AST_BACKSPACE_STMT, ast_list_single($2), NULL); }
    | KW_BACKSPACE_TOK '(' io_control_list ')' EOS
        { $$ = ast_io_stmt(AST_BACKSPACE_STMT, $3, NULL); }
    ;

rewind_stmt
    : KW_REWIND_TOK unit_expr EOS
        { $$ = ast_io_stmt(AST_REWIND_STMT, ast_list_single($2), NULL); }
    | KW_REWIND_TOK '(' io_control_list ')' EOS
        { $$ = ast_io_stmt(AST_REWIND_STMT, $3, NULL); }
    ;

endfile_stmt
    : KW_ENDFILE_TOK unit_expr EOS
        { $$ = ast_io_stmt(AST_ENDFILE_STMT, ast_list_single($2), NULL); }
    | KW_ENDFILE_TOK '(' io_control_list ')' EOS
        { $$ = ast_io_stmt(AST_ENDFILE_STMT, $3, NULL); }
    ;

io_control_list
    : io_control_spec           { $$ = ast_list_single($1); }
    | io_control_list ',' io_control_spec
        { ast_list_append($1, $3); $$ = $1; }
    ;

io_control_spec
    : expr                      { $$ = ast_io_control(NULL, $1); }
    | '*'                       { $$ = ast_io_control(NULL, NULL); }
    | kw_ident '=' expr         { $$ = ast_io_control($1.str, $3); }
    | kw_ident '=' '*'          { $$ = ast_io_control($1.str, NULL); }
    ;

io_item_list
    : expr                      { $$ = ast_list_single($1); }
    | io_item_list ',' expr     { ast_list_append($1, $3); $$ = $1; }
    ;

/* =========================================================================
 * SELECT CASE & WHERE Constructs (ISO F90 R808, R738)
 * ========================================================================= */

select_case_construct
    : select_case_stmt case_block_list end_select_stmt
        { $$ = ast_select_case(NULL, $1, $2); }
    | name ':' select_case_stmt case_block_list end_select_stmt
        { $$ = ast_select_case($1.str, $3, $4); }
    ;

select_case_stmt
    : KW_SELECT_TOK KW_CASE_TOK '(' expr ')' EOS
        { $$ = $4; }
    ;

case_block_list
    : case_stmt execution_part
        { $$ = ast_list_single(ast_case_block($1, $2)); }
    | case_block_list case_stmt execution_part
        { ast_list_append($1, ast_case_block($2, $3)); $$ = $1; }
    ;

case_stmt
    : KW_CASE_TOK '(' case_selector_list ')' EOS
        { $$ = ast_case_selector(false, $3); }
    | KW_CASE_TOK KW_DEFAULT_TOK EOS
        { $$ = ast_case_selector(true, NULL); }
    ;

case_selector_list
    : case_selector             { $$ = ast_list_single($1); }
    | case_selector_list ',' case_selector
        { ast_list_append($1, $3); $$ = $1; }
    ;

case_selector
    : expr                      { $$ = $1; }
    | expr ':'                  { $$ = ast_section_subscript($1, NULL, NULL); }
    | ':' expr                  { $$ = ast_section_subscript(NULL, $2, NULL); }
    | expr ':' expr             { $$ = ast_section_subscript($1, $3, NULL); }
    ;

end_select_stmt
    : KW_END_TOK KW_SELECT_TOK EOS
    | KW_ENDSELECT_TOK EOS
    | KW_END_TOK KW_SELECT_TOK name EOS
    | KW_ENDSELECT_TOK name EOS
    ;

/* Split masked vs. unmasked ELSEWHERE to eliminate S/R conflicts. */
where_construct
    : where_construct_stmt where_body_list end_where_stmt
        { $$ = ast_where_construct($1, ast_stmt_list($2), NULL, NULL); }
    | where_construct_stmt where_body_list plain_elsewhere_stmt
      where_body_list end_where_stmt
        { $$ = ast_where_construct($1, ast_stmt_list($2), NULL,
                                   ast_stmt_list($4)); }
    | where_construct_stmt where_body_list masked_elsewhere_list end_where_stmt
        { $$ = ast_where_construct($1, ast_stmt_list($2), $3, NULL); }
    | where_construct_stmt where_body_list masked_elsewhere_list
      plain_elsewhere_stmt where_body_list end_where_stmt
        { $$ = ast_where_construct($1, ast_stmt_list($2), $3,
                                   ast_stmt_list($5)); }
    ;

where_construct_stmt
    : KW_WHERE_TOK '(' expr ')' EOS
        { $$ = $3; }
    ;

where_body_list
    : assignment_stmt           { $$ = ast_list_single($1); }
    | where_body_list assignment_stmt
        { ast_list_append($1, $2); $$ = $1; }
    ;

masked_elsewhere_list
    : masked_elsewhere_stmt where_body_list
        { $$ = ast_list_single(ast_elsewhere_block($1, ast_stmt_list($2))); }
    | masked_elsewhere_list masked_elsewhere_stmt where_body_list
        {
            ast_list_append($1, ast_elsewhere_block($2, ast_stmt_list($3)));
            $$ = $1;
        }
    ;

masked_elsewhere_stmt
    : KW_ELSEWHERE_TOK '(' expr ')' EOS
        { $$ = $3; }
    | KW_ELSE_TOK KW_WHERE_TOK '(' expr ')' EOS
        { $$ = $4; }
    ;

plain_elsewhere_stmt
    : KW_ELSEWHERE_TOK EOS
    | KW_ELSE_TOK KW_WHERE_TOK EOS
    ;

end_where_stmt
    : KW_END_TOK KW_WHERE_TOK EOS
    | KW_ENDWHERE_TOK EOS
    ;

where_stmt
    : KW_WHERE_TOK '(' expr ')' assignment_stmt
        { $$ = ast_where_stmt($3, $5); }
    ;

/* =========================================================================
 * GOTO, Labels, Legacy F77 Control (ISO F90 8.2)
 * ========================================================================= */

goto_stmt
    : KW_GOTO_TOK INT_LIT EOS               { $$ = ast_goto_stmt((int)$2); }
    | KW_GO_TOK KW_TO_TOK INT_LIT EOS       { $$ = ast_goto_stmt((int)$3); }
    ;

computed_goto_stmt
    : KW_GOTO_TOK '(' label_list ')' expr EOS
        { $$ = ast_computed_goto($3, $5); }
    | KW_GOTO_TOK '(' label_list ')' ',' expr EOS
        { $$ = ast_computed_goto($3, $6); }
    | KW_GO_TOK KW_TO_TOK '(' label_list ')' expr EOS
        { $$ = ast_computed_goto($4, $6); }
    | KW_GO_TOK KW_TO_TOK '(' label_list ')' ',' expr EOS
        { $$ = ast_computed_goto($4, $7); }
    ;

label_list
    : INT_LIT                   { $$ = ast_list_single(ast_int($1)); }
    | label_list ',' INT_LIT    { ast_list_append($1, ast_int($3)); $$ = $1; }
    ;

arithmetic_if_stmt
    : KW_IF_TOK '(' expr ')' INT_LIT ',' INT_LIT ',' INT_LIT EOS
        { $$ = ast_arithmetic_if($3, (int)$5, (int)$7, (int)$9); }
    ;

pause_stmt
    : KW_PAUSE_TOK EOS          { $$ = ast_pause_stmt(NULL); }
    | KW_PAUSE_TOK expr EOS     { $$ = ast_pause_stmt($2); }
    ;

assign_stmt
    : KW_ASSIGN_TOK INT_LIT KW_TO_TOK name EOS
        { $$ = ast_assignment(ast_name($4.str), ast_int($2)); }
    ;

assigned_goto_stmt
    : KW_GOTO_TOK name EOS
        { $$ = ast_goto_assigned($2.str, NULL); }
    | KW_GO_TOK KW_TO_TOK name EOS
        { $$ = ast_goto_assigned($3.str, NULL); }
    | KW_GOTO_TOK name '(' label_list ')' EOS
        { $$ = ast_goto_assigned($2.str, $4); }
    | KW_GO_TOK KW_TO_TOK name '(' label_list ')' EOS
        { $$ = ast_goto_assigned($3.str, $5); }
    | KW_GOTO_TOK name ',' '(' label_list ')' EOS
        { $$ = ast_goto_assigned($2.str, $5); }
    | KW_GO_TOK KW_TO_TOK name ',' '(' label_list ')' EOS
        { $$ = ast_goto_assigned($3.str, $6); }
    ;

labeled_stmt
    : INT_LIT action_stmt       { $$ = ast_labeled_stmt((int)$1, $2); }
    ;

/* =========================================================================
 * Derived Types (ISO F90 R422)
 * ========================================================================= */

derived_type_def
    : derived_type_stmt private_seq_opt component_def_list end_type_stmt
        {
            $$ = ast_derived_type_def($1->data.name.id, $3);
            ast_free($1);
        }
    ;

private_seq_opt
    : /* empty */
    | private_seq_opt KW_SEQUENCE_TOK EOS
    | private_seq_opt KW_PRIVATE_TOK EOS
    ;

derived_type_stmt
    : KW_TYPE_TOK name EOS                  { $$ = ast_name($2.str); }
    | KW_TYPE_TOK COLONCOLON name EOS       { $$ = ast_name($3.str); }
    | KW_TYPE_TOK ',' KW_PUBLIC_TOK COLONCOLON name EOS
        { $$ = ast_name($5.str); }
    | KW_TYPE_TOK ',' KW_PRIVATE_TOK COLONCOLON name EOS
        { $$ = ast_name($5.str); }
    ;

component_def_list
    : component_def             { $$ = ast_list_single($1); }
    | component_def_list component_def
        { ast_list_append($1, $2); $$ = $1; }
    ;

component_def
    : type_spec COLONCOLON entity_decl_list EOS
        { $$ = ast_component_def($1, NULL, $3); }
    | type_spec ',' attr_spec_list COLONCOLON entity_decl_list EOS
        { $$ = ast_component_def($1, $3, $5); }
    | type_spec entity_decl_list EOS
        { $$ = ast_component_def($1, NULL, $2); }
    ;

end_type_stmt
    : KW_END_TOK KW_TYPE_TOK EOS
    | KW_END_TOK KW_TYPE_TOK name EOS
    ;

/* =========================================================================
 * DATA, COMMON, EQUIVALENCE, NAMELIST, SAVE, Access, Allocation
 * ========================================================================= */

data_stmt
    : KW_DATA_TOK data_stmt_set_list EOS
        { $$ = ast_data_stmt($2); }
    ;

data_stmt_set_list
    : data_stmt_set             { $$ = ast_list_single($1); }
    | data_stmt_set_list data_stmt_set
        { ast_list_append($1, $2); $$ = $1; }
    | data_stmt_set_list ',' data_stmt_set
        { ast_list_append($1, $3); $$ = $1; }
    ;

data_stmt_set
    : data_object_list '/' data_value_list '/'
        { $$ = ast_data_set($1, $3); }
    ;

data_object_list
    : data_object               { $$ = ast_list_single($1); }
    | data_object_list ',' data_object
        { ast_list_append($1, $3); $$ = $1; }
    ;

data_object
    : name                      { $$ = ast_name($1.str); }
    | name '(' section_subscript_list ')'
        { $$ = ast_designator(ast_name($1.str), $3); }
    | '(' data_object_list ',' do_spec ')'
        {
            $$ = ast_implied_do($2,
                                $4->data.do_control.var,
                                $4->data.do_control.start,
                                $4->data.do_control.end,
                                $4->data.do_control.stride);
            $4->data.do_control.start = NULL;
            $4->data.do_control.end = NULL;
            $4->data.do_control.stride = NULL;
            ast_free($4);
        }
    ;

data_value_list
    : data_value                { $$ = ast_list_single($1); }
    | data_value_list ',' data_value
        { ast_list_append($1, $3); $$ = $1; }
    ;

data_literal
    : INT_LIT                   { $$ = ast_int($1); }
    | REAL_LIT                  { $$ = ast_real($1); }
    | CHAR_LIT                  { $$ = ast_string($1); }
    | BOZ_LIT                   { $$ = ast_boz($1[0], $1 + 2); }
    | OP_TRUE                   { $$ = ast_logical(1); }
    | OP_FALSE                  { $$ = ast_logical(0); }
    | name                      { $$ = ast_name($1.str); }
    | '(' signed_num ',' signed_num ')'
        { $$ = ast_complex($2, $4); }
    | '-' INT_LIT               { $$ = ast_unaryop(FOP_NEG, ast_int($2)); }
    | '-' REAL_LIT              { $$ = ast_unaryop(FOP_NEG, ast_real($2)); }
    | '+' INT_LIT               { $$ = ast_unaryop(FOP_POS, ast_int($2)); }
    | '+' REAL_LIT              { $$ = ast_unaryop(FOP_POS, ast_real($2)); }
    ;

data_value
    : data_literal              { $$ = $1; }
    | INT_LIT '*' data_literal  { $$ = ast_binop(FOP_MUL, ast_int($1), $3); }
    ;

/* COMMON statement (ISO F90 R548): conflict-free optional comma before /blk/ */
common_stmt
    : KW_COMMON_TOK common_items EOS
        { $$ = ast_common_stmt($2); }
    ;

common_items
    : '/' name '/' designator
        { $$ = ast_list_single(ast_common_block($2.str, ast_list_single($4))); }
    | SLASHSLASH designator
        { $$ = ast_list_single(ast_common_block(NULL, ast_list_single($2))); }
    | designator
        { $$ = ast_list_single(ast_common_block(NULL, ast_list_single($1))); }
    | common_items ',' designator
        {
            AstNode *blk = $1->items[$1->count - 1];
            ast_list_append(blk->data.common_block.objects, $3);
            $$ = $1;
        }
    | common_items '/' name '/' designator
        {
            ast_list_append($1, ast_common_block($3.str, ast_list_single($5)));
            $$ = $1;
        }
    | common_items ',' '/' name '/' designator
        {
            ast_list_append($1, ast_common_block($4.str, ast_list_single($6)));
            $$ = $1;
        }
    | common_items SLASHSLASH designator
        {
            ast_list_append($1, ast_common_block(NULL, ast_list_single($3)));
            $$ = $1;
        }
    | common_items ',' SLASHSLASH designator
        {
            ast_list_append($1, ast_common_block(NULL, ast_list_single($4)));
            $$ = $1;
        }
    ;

common_object_list
    : designator                { $$ = ast_list_single($1); }
    | common_object_list ',' designator
        { ast_list_append($1, $3); $$ = $1; }
    ;

equivalence_stmt
    : KW_EQUIVALENCE_TOK equivalence_set_list EOS
        { $$ = ast_equivalence_stmt($2); }
    ;

equivalence_set_list
    : equivalence_set           { $$ = ast_list_single($1); }
    | equivalence_set_list ',' equivalence_set
        { ast_list_append($1, $3); $$ = $1; }
    ;

equivalence_set
    : '(' common_object_list ')'
        { $$ = ast_stmt_list($2); }
    ;

namelist_stmt
    : KW_NAMELIST_TOK namelist_items EOS
        { $$ = ast_namelist_stmt($2); }
    ;

namelist_items
    : '/' name '/' name
        { $$ = ast_list_single(
            ast_common_block($2.str, ast_list_single(ast_name($4.str)))); }
    | namelist_items ',' name
        {
            AstNode *grp = $1->items[$1->count - 1];
            ast_list_append(grp->data.common_block.objects, ast_name($3.str));
            $$ = $1;
        }
    | namelist_items '/' name '/' name
        {
            ast_list_append($1, ast_common_block(
                $3.str, ast_list_single(ast_name($5.str))));
            $$ = $1;
        }
    | namelist_items ',' '/' name '/' name
        {
            ast_list_append($1, ast_common_block(
                $4.str, ast_list_single(ast_name($6.str))));
            $$ = $1;
        }
    ;

save_stmt
    : KW_SAVE_TOK EOS           { $$ = ast_save_stmt(NULL); }
    | KW_SAVE_TOK save_item_list EOS
        { $$ = ast_save_stmt($2); }
    | KW_SAVE_TOK COLONCOLON save_item_list EOS
        { $$ = ast_save_stmt($3); }
    ;

save_item_list
    : save_item                 { $$ = ast_list_single($1); }
    | save_item_list ',' save_item
        { ast_list_append($1, $3); $$ = $1; }
    ;

save_item
    : name                      { $$ = ast_name($1.str); }
    | '/' name '/'              { $$ = ast_common_block($2.str, NULL); }
    ;

external_stmt
    : KW_EXTERNAL_TOK name_list EOS
        { $$ = ast_external_stmt($2); }
    | KW_EXTERNAL_TOK COLONCOLON name_list EOS
        { $$ = ast_external_stmt($3); }
    ;

intrinsic_stmt
    : KW_INTRINSIC_TOK name_list EOS
        { $$ = ast_intrinsic_stmt($2); }
    | KW_INTRINSIC_TOK COLONCOLON name_list EOS
        { $$ = ast_intrinsic_stmt($3); }
    ;

dimension_stmt
    : KW_DIMENSION_TOK dimension_decl_list EOS
        { $$ = ast_type_decl(NULL,
                             ast_list_single(ast_attr_spec(ATTR_DIMENSION, NULL)),
                             $2); }
    | KW_DIMENSION_TOK COLONCOLON dimension_decl_list EOS
        { $$ = ast_type_decl(NULL,
                             ast_list_single(ast_attr_spec(ATTR_DIMENSION, NULL)),
                             $3); }
    ;

dimension_decl_list
    : dimension_decl            { $$ = ast_list_single($1); }
    | dimension_decl_list ',' dimension_decl
        { ast_list_append($1, $3); $$ = $1; }
    ;

dimension_decl
    : name '(' section_subscript_list ')'
        { $$ = ast_entity_decl($1.str, ast_array_spec($3), NULL, NULL); }
    ;

access_stmt
    : KW_PUBLIC_TOK EOS                     { $$ = ast_access_stmt(true, NULL); }
    | KW_PUBLIC_TOK access_id_list EOS      { $$ = ast_access_stmt(true, $2); }
    | KW_PUBLIC_TOK COLONCOLON access_id_list EOS
        { $$ = ast_access_stmt(true, $3); }
    | KW_PRIVATE_TOK EOS                    { $$ = ast_access_stmt(false, NULL); }
    | KW_PRIVATE_TOK access_id_list EOS     { $$ = ast_access_stmt(false, $2); }
    | KW_PRIVATE_TOK COLONCOLON access_id_list EOS
        { $$ = ast_access_stmt(false, $3); }
    ;

access_id_list
    : generic_spec              { $$ = ast_list_single($1); }
    | access_id_list ',' generic_spec
        { ast_list_append($1, $3); $$ = $1; }
    ;

allocate_stmt
    : KW_ALLOCATE_TOK '(' allocation_list ')' EOS
        { $$ = ast_allocate_stmt($3, NULL); }
    | KW_ALLOCATE_TOK '(' allocation_list ',' KW_STAT_TOK '=' name ')' EOS
        { $$ = ast_allocate_stmt($3, ast_name($7.str)); }
    ;

allocation_list
    : allocation                { $$ = ast_list_single($1); }
    | allocation_list ',' allocation
        { ast_list_append($1, $3); $$ = $1; }
    ;

allocation
    : designator                { $$ = $1; }
    ;

deallocate_stmt
    : KW_DEALLOCATE_TOK '(' name_list ')' EOS
        { $$ = ast_deallocate_stmt($3, NULL); }
    | KW_DEALLOCATE_TOK '(' name_list ',' KW_STAT_TOK '=' name ')' EOS
        { $$ = ast_deallocate_stmt($3, ast_name($7.str)); }
    ;

nullify_stmt
    : KW_NULLIFY_TOK '(' common_object_list ')' EOS
        { $$ = ast_nullify_stmt($3); }
    ;

block_data
    : block_data_stmt specification_part end_block_data_stmt
        {
            const char *bname = $1 ? $1->data.name.id : NULL;
            $$ = ast_block_data(bname, $2);
            ast_free($1);
        }
    ;

block_data_stmt
    : KW_BLOCK_TOK KW_DATA_TOK EOS          { $$ = NULL; }
    | KW_BLOCK_TOK KW_DATA_TOK name EOS     { $$ = ast_name($3.str); }
    ;

end_block_data_stmt
    : KW_END_TOK EOS
    | KW_END_TOK KW_BLOCK_TOK KW_DATA_TOK EOS
    | KW_END_TOK KW_BLOCK_TOK KW_DATA_TOK name EOS
    ;

entry_stmt
    : KW_ENTRY_TOK name EOS
        { $$ = ast_entry_stmt($2.str, NULL, NULL); }
    | KW_ENTRY_TOK name '(' ')' EOS
        { $$ = ast_entry_stmt($2.str, ast_list_new(), NULL); }
    | KW_ENTRY_TOK name '(' dummy_arg_list ')' EOS
        { $$ = ast_entry_stmt($2.str, $4, NULL); }
    | KW_ENTRY_TOK name '(' dummy_arg_list ')' KW_RESULT_TOK '(' name ')' EOS
        { $$ = ast_entry_stmt($2.str, $4, $8.str); }
    ;

format_stmt
    : INT_LIT KW_FORMAT_TOK FORMAT_SPEC EOS
        { $$ = ast_format_stmt((int)$1, $3); }
    ;

include_stmt
    : KW_INCLUDE_TOK CHAR_LIT EOS
        { $$ = ast_include_stmt($2); }
    ;

%%
