/*
 * fortran.y - Fortran 90 POSIX Yacc Grammar
 *
 * Covers: declarations, expressions, control constructs, I/O
 */

%{
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include "ast.h"
#include "tokenizer.h"

extern int yylex(void);
extern int yylineno;
extern void yyerror(const char *s);

/* Global to hold the parsed AST */
extern AstNode *parsed_ast;
%}

/* ========== Semantic Value Union ========== */
%union {
    long long ival;
    double dval;
    char *sval;
    AstNode *node;
    AstList *list;
    struct {
        char *str;
        int kw;
    } name;
    int op;
    struct {
        AstList *spec;
        AstList *exec;
    } body;
}

/* ========== Token Declarations ========== */
%token <name> NAME 258
%token <ival> INT_LIT 259
%token <dval> REAL_LIT 260
%token <sval> CHAR_LIT 261
%token <sval> BOZ_LIT 262
%token EOS 263

/* Multi-character operators */
%token COLONCOLON 300       /* :: */
%token ARROW 301            /* => */
%token STARSTAR 302         /* ** */
%token SLASHSLASH 303       /* // */
%token LPAREN_SLASH 304     /* (/ */
%token SLASH_RPAREN 305     /* /) */
%token EQEQ 306             /* == */
%token SLASHEQ 307          /* /= */
%token LTEQ 308             /* <= */
%token GTEQ 309             /* >= */

/* Dot operators */
%token OP_NOT 400
%token OP_AND 401
%token OP_OR 402
%token OP_EQV 403
%token OP_NEQV 404
%token OP_EQ 405
%token OP_NE 406
%token OP_LT 407
%token OP_LE 408
%token OP_GT 409
%token OP_GE 410
%token OP_TRUE 411
%token OP_FALSE 412
%token DEFINED_OP 413

/* Keyword tokens (to resolve grammar ambiguities) */
%token <name> KW_PROGRAM_TOK 500
%token <name> KW_END_TOK 501
%token <name> KW_INTEGER_TOK 502
%token <name> KW_REAL_TOK 503
%token <name> KW_DOUBLE_TOK 504
%token <name> KW_PRECISION_TOK 505
%token <name> KW_COMPLEX_TOK 506
%token <name> KW_CHARACTER_TOK 507
%token <name> KW_LOGICAL_TOK 508
%token <name> KW_IMPLICIT_TOK 509
%token <name> KW_NONE_TOK 510
%token <name> KW_IF_TOK 511
%token <name> KW_THEN_TOK 512
%token <name> KW_ELSE_TOK 513
%token <name> KW_ELSEIF_TOK 514
%token <name> KW_ENDIF_TOK 515
%token <name> KW_DO_TOK 516
%token <name> KW_WHILE_TOK 517
%token <name> KW_ENDDO_TOK 518
%token <name> KW_PRINT_TOK 519
%token <name> KW_CALL_TOK 520
%token <name> KW_CONTINUE_TOK 521
%token <name> KW_CYCLE_TOK 522
%token <name> KW_EXIT_TOK 523
%token <name> KW_RETURN_TOK 524
%token <name> KW_STOP_TOK 525
%token <name> KW_PARAMETER_TOK 526
%token <name> KW_ALLOCATABLE_TOK 527
%token <name> KW_POINTER_TOK 528
%token <name> KW_TARGET_TOK 529
%token <name> KW_SAVE_TOK 530
%token <name> KW_INTENT_TOK 531
%token <name> KW_IN_TOK 532
%token <name> KW_OUT_TOK 533
%token <name> KW_INOUT_TOK 534
%token <name> KW_OPTIONAL_TOK 535
%token <name> KW_DIMENSION_TOK 536
%token <name> KW_KIND_TOK 537
%token <name> KW_LEN_TOK 538

/* Phase 1: SUBROUTINE/FUNCTION tokens */
%token <name> KW_SUBROUTINE_TOK 540
%token <name> KW_FUNCTION_TOK 541
%token <name> KW_CONTAINS_TOK 542
%token <name> KW_RESULT_TOK 543
%token <name> KW_RECURSIVE_TOK 544
%token <name> KW_PURE_TOK 545
%token <name> KW_ELEMENTAL_TOK 546

/* Phase 2: I/O tokens */
%token <name> KW_READ_TOK 550
%token <name> KW_WRITE_TOK 551
%token <name> KW_OPEN_TOK 552
%token <name> KW_CLOSE_TOK 553
%token <name> KW_INQUIRE_TOK 554
%token <name> KW_BACKSPACE_TOK 555
%token <name> KW_REWIND_TOK 556
%token <name> KW_ENDFILE_TOK 557
%token <name> KW_FORMAT_TOK 558

/* Phase 3: MODULE/USE tokens */
%token <name> KW_MODULE_TOK 560
%token <name> KW_USE_TOK 561
%token <name> KW_ONLY_TOK 562
%token <name> KW_INTERFACE_TOK 563
%token <name> KW_PROCEDURE_TOK 564

/* Phase 4: Control flow tokens */
%token <name> KW_SELECT_TOK 570
%token <name> KW_CASE_TOK 571
%token <name> KW_DEFAULT_TOK 572
%token <name> KW_ENDSELECT_TOK 573
%token <name> KW_WHERE_TOK 574
%token <name> KW_ELSEWHERE_TOK 575
%token <name> KW_ENDWHERE_TOK 576
%token <name> KW_FORALL_TOK 577
%token <name> KW_ENDFORALL_TOK 578
%token <name> KW_GOTO_TOK 579
%token <name> KW_GO_TOK 580
%token <name> KW_TO_TOK 581
%token <name> KW_PAUSE_TOK 582

/* Phase 5: Declaration tokens */
%token <name> KW_TYPE_TOK 590
%token <name> KW_SEQUENCE_TOK 591
%token <name> KW_DATA_TOK 592
%token <name> KW_COMMON_TOK 593
%token <name> KW_EQUIVALENCE_TOK 594
%token <name> KW_NAMELIST_TOK 595
%token <name> KW_EXTERNAL_TOK 596
%token <name> KW_INTRINSIC_TOK 597
%token <name> KW_PUBLIC_TOK 598
%token <name> KW_PRIVATE_TOK 599

/* Phase 6: Memory management tokens */
%token <name> KW_ALLOCATE_TOK 600
%token <name> KW_DEALLOCATE_TOK 601
%token <name> KW_NULLIFY_TOK 602
%token <name> KW_STAT_TOK 603

/* Phase 7: Program unit tokens */
%token <name> KW_BLOCK_TOK 610
%token <name> KW_ENTRY_TOK 611
%token <name> KW_OPERATOR_TOK 612
%token <name> KW_ASSIGNMENT_TOK 613
%token <name> KW_ASSIGN_TOK 614
%token <name> KW_INCLUDE_TOK 615

/* ========== Operator Precedence ========== */
%left OP_EQV OP_NEQV
%left OP_OR
%left OP_AND
%right OP_NOT
%nonassoc OP_EQ OP_NE OP_LT OP_LE OP_GT OP_GE EQEQ SLASHEQ '<' '>' LTEQ GTEQ
%left SLASHSLASH
%left '+' '-'
%left '*' '/'
%right STARSTAR
%right UMINUS UPLUS

/* ========== Non-terminal Types ========== */
%type <node> program program_unit main_program
%type <node> program_stmt end_program_stmt
%type <body> program_body
%type <node> specification_part execution_part
%type <node> executable_construct simple_stmt
%type <node> specification_stmt type_declaration_stmt implicit_stmt implicit_spec implicit_type_name
%type <list> implicit_spec_list letter_spec_list
%type <node> parameter_stmt parameter_def
%type <list> parameter_def_list
%type <node> type_spec intrinsic_type_spec
%type <node> kind_selector char_selector
%type <node> entity_decl
%type <node> executable_stmt assignment_stmt if_stmt print_stmt call_stmt
%type <node> action_stmt
%type <node> if_construct if_then_stmt else_if_stmt else_stmt end_if_stmt
%type <node> do_construct do_stmt end_do_stmt
%type <node> expr or_expr and_expr not_expr rel_expr concat_expr
%type <node> add_expr mult_expr power_expr unary_expr primary
%type <node> designator array_section substring_ref function_reference
%type <node> actual_arg section_subscript
%type <list> program_unit_list specification_part_list execution_part_list
%type <list> entity_decl_list attr_spec_list
%type <list> actual_arg_list section_subscript_list
%type <list> else_if_list
%type <node> attr_spec
/* Phase 1: SUBROUTINE/FUNCTION */
%type <node> subroutine_subprogram subroutine_stmt end_subroutine_stmt
%type <node> function_subprogram function_stmt end_function_stmt
%type <list> dummy_arg_list name_list
%type <node> contains_part
%type <list> internal_subprogram_list
%type <node> internal_subprogram
/* Phase 2: I/O */
%type <node> read_stmt write_stmt open_stmt close_stmt inquire_stmt
%type <node> backspace_stmt rewind_stmt endfile_stmt
%type <node> io_control_spec io_item io_implied_do
%type <list> io_control_list io_item_list
/* Phase 3: MODULE/USE */
%type <node> module module_stmt end_module_stmt
%type <node> use_stmt rename only
%type <list> rename_list only_list
%type <node> interface_block interface_stmt end_interface_stmt
%type <node> interface_spec module_procedure_stmt
%type <list> interface_body
/* Phase 4: SELECT CASE */
%type <node> select_case_construct select_case_stmt end_select_stmt
%type <node> case_stmt case_selector
%type <list> case_block_list case_selector_list
/* Phase 4: WHERE */
%type <node> where_construct where_construct_stmt end_where_stmt elsewhere_stmt where_stmt
%type <list> where_body_list masked_elsewhere_list
/* Phase 4: FORALL */
%type <node> forall_construct forall_construct_stmt end_forall_stmt forall_stmt forall_triplet
%type <list> forall_triplet_list forall_body_list
/* Phase 4: GOTO and labeled */
%type <node> goto_stmt computed_goto_stmt arithmetic_if_stmt pause_stmt labeled_stmt assign_stmt assigned_goto_stmt
%type <node> labeled_do_stmt
%type <list> label_list
/* Phase 5: Declaration statements */
%type <node> derived_type_def derived_type_stmt end_type_stmt component_def
%type <list> component_def_list
%type <node> data_stmt data_stmt_set data_object data_value data_literal
%type <list> data_stmt_set_list data_object_list data_value_list
%type <node> common_stmt common_block
%type <list> common_block_list common_object_list
%type <node> equivalence_stmt equivalence_set
%type <list> equivalence_set_list
%type <node> namelist_stmt namelist_group
%type <list> namelist_group_list
%type <node> save_stmt external_stmt intrinsic_stmt
%type <node> access_stmt dimension_stmt dimension_decl
%type <list> dimension_decl_list
/* Phase 6: Allocation */
%type <node> allocate_stmt deallocate_stmt nullify_stmt allocation
%type <list> allocation_list
%type <node> pointer_assignment_stmt
/* Array constructor with implied-do */
%type <node> ac_implied_do do_spec
%type <list> expr_list
/* Phase 7: Program units */
%type <node> block_data block_data_stmt end_block_data_stmt
%type <node> entry_stmt
/* Phase 8: FORMAT statement */
%type <node> format_stmt
/* Phase 11: INCLUDE statement */
%type <node> include_stmt
/* Phase 9: Operator/Assignment interfaces */
%type <node> defined_operator
/* Phase 10: Function prefixes */
%type <node> function_prefix
/* Fortran keywords are not reserved - they can be used as identifiers */
%type <name> name

/* ========== Start Symbol ========== */
%start program

%%

/* ========== Name (allows some keywords as identifiers) ========== */
/* Fortran keywords are NOT reserved - they can be used as variable names.
   However, allowing ALL keywords creates parsing ambiguities.
   Only include keywords that don't start statements/constructs. */
name
    : NAME { $$ = $1; }
    /* Type keywords - rarely used as variable names but allowed */
    | KW_INTEGER_TOK { $$ = $1; }
    | KW_REAL_TOK { $$ = $1; }
    | KW_DOUBLE_TOK { $$ = $1; }
    | KW_PRECISION_TOK { $$ = $1; }
    | KW_COMPLEX_TOK { $$ = $1; }
    | KW_CHARACTER_TOK { $$ = $1; }
    | KW_LOGICAL_TOK { $$ = $1; }
    /* Attribute keywords */
    | KW_PARAMETER_TOK { $$ = $1; }
    | KW_ALLOCATABLE_TOK { $$ = $1; }
    | KW_POINTER_TOK { $$ = $1; }
    | KW_TARGET_TOK { $$ = $1; }
    | KW_OPTIONAL_TOK { $$ = $1; }
    | KW_DIMENSION_TOK { $$ = $1; }
    | KW_KIND_TOK { $$ = $1; }
    | KW_LEN_TOK { $$ = $1; }
    | KW_IN_TOK { $$ = $1; }
    | KW_OUT_TOK { $$ = $1; }
    | KW_INOUT_TOK { $$ = $1; }
    /* RESULT is commonly used as variable name */
    | KW_RESULT_TOK { $$ = $1; }
    /* Other non-statement-starting keywords */
    | KW_RECURSIVE_TOK { $$ = $1; }
    | KW_PURE_TOK { $$ = $1; }
    | KW_ELEMENTAL_TOK { $$ = $1; }
    | KW_ONLY_TOK { $$ = $1; }
    | KW_PROCEDURE_TOK { $$ = $1; }
    | KW_DEFAULT_TOK { $$ = $1; }
    | KW_SEQUENCE_TOK { $$ = $1; }
    | KW_STAT_TOK { $$ = $1; }
    | KW_OPERATOR_TOK { $$ = $1; }
    | KW_ASSIGNMENT_TOK { $$ = $1; }
    | KW_NONE_TOK { $$ = $1; }
    ;

/* ========== Program Structure ========== */

program
    : program_unit_list
        { parsed_ast = ast_translation_unit($1); }
    ;

program_unit_list
    : program_unit
        { $$ = ast_list_single($1); }
    | program_unit_list program_unit
        { ast_list_append($1, $2); $$ = $1; }
    ;

program_unit
    : main_program
        { $$ = $1; }
    | subroutine_subprogram
        { $$ = $1; }
    | function_subprogram
        { $$ = $1; }
    | module
        { $$ = $1; }
    | block_data
        { $$ = $1; }
    ;

main_program
    : program_stmt program_body end_program_stmt
        {
            AstNode *spec = $2.spec ? ast_spec_part($2.spec) : NULL;
            AstNode *exec = $2.exec ? ast_exec_part($2.exec) : NULL;
            $$ = ast_program($1 ? ((AstNode*)$1)->data.name.id : NULL, spec, exec, NULL);
        }
    ;

program_stmt
    : KW_PROGRAM_TOK NAME EOS
        { $$ = ast_name($2.str); }
    ;

end_program_stmt
    : KW_END_TOK EOS
        { $$ = NULL; }
    | KW_END_TOK KW_PROGRAM_TOK EOS
        { $$ = NULL; }
    | KW_END_TOK KW_PROGRAM_TOK NAME EOS
        { $$ = NULL; }
    ;

/* ========== SUBROUTINE ========== */

subroutine_subprogram
    : subroutine_stmt program_body end_subroutine_stmt
        {
            AstNode *spec = $2.spec ? ast_spec_part($2.spec) : NULL;
            AstNode *exec = $2.exec ? ast_exec_part($2.exec) : NULL;
            $$ = ast_subroutine($1 ? ((AstNode*)$1)->data.name.id : NULL, NULL, spec, exec, NULL);
        }
    ;

subroutine_stmt
    : KW_SUBROUTINE_TOK NAME EOS
        { $$ = ast_name($2.str); }
    | KW_SUBROUTINE_TOK NAME '(' ')' EOS
        { $$ = ast_name($2.str); }
    | KW_SUBROUTINE_TOK NAME '(' dummy_arg_list ')' EOS
        { $$ = ast_name($2.str); /* TODO: store args */ }
    /* Subroutine with prefix (RECURSIVE/PURE/ELEMENTAL) */
    | KW_RECURSIVE_TOK KW_SUBROUTINE_TOK NAME EOS
        { $$ = ast_name($3.str); }
    | KW_RECURSIVE_TOK KW_SUBROUTINE_TOK NAME '(' ')' EOS
        { $$ = ast_name($3.str); }
    | KW_RECURSIVE_TOK KW_SUBROUTINE_TOK NAME '(' dummy_arg_list ')' EOS
        { $$ = ast_name($3.str); }
    | KW_PURE_TOK KW_SUBROUTINE_TOK NAME EOS
        { $$ = ast_name($3.str); }
    | KW_PURE_TOK KW_SUBROUTINE_TOK NAME '(' ')' EOS
        { $$ = ast_name($3.str); }
    | KW_PURE_TOK KW_SUBROUTINE_TOK NAME '(' dummy_arg_list ')' EOS
        { $$ = ast_name($3.str); }
    | KW_ELEMENTAL_TOK KW_SUBROUTINE_TOK NAME EOS
        { $$ = ast_name($3.str); }
    | KW_ELEMENTAL_TOK KW_SUBROUTINE_TOK NAME '(' ')' EOS
        { $$ = ast_name($3.str); }
    | KW_ELEMENTAL_TOK KW_SUBROUTINE_TOK NAME '(' dummy_arg_list ')' EOS
        { $$ = ast_name($3.str); }
    ;

end_subroutine_stmt
    : KW_END_TOK EOS
        { $$ = NULL; }
    | KW_END_TOK KW_SUBROUTINE_TOK EOS
        { $$ = NULL; }
    | KW_END_TOK KW_SUBROUTINE_TOK NAME EOS
        { $$ = NULL; }
    ;

dummy_arg_list
    : name
        { $$ = ast_list_single(ast_name($1.str)); }
    | '*'
        { $$ = ast_list_single(ast_name("*")); }  /* Alternate return */
    | dummy_arg_list ',' name
        { ast_list_append($1, ast_name($3.str)); $$ = $1; }
    | dummy_arg_list ',' '*'
        { ast_list_append($1, ast_name("*")); $$ = $1; }  /* Alternate return */
    ;

/* ========== FUNCTION ========== */

function_subprogram
    : function_stmt program_body end_function_stmt
        {
            AstNode *spec = $2.spec ? ast_spec_part($2.spec) : NULL;
            AstNode *exec = $2.exec ? ast_exec_part($2.exec) : NULL;
            $$ = ast_function($1 ? ((AstNode*)$1)->data.name.id : NULL, NULL, NULL, NULL, spec, exec, NULL);
        }
    ;

function_stmt
    : KW_FUNCTION_TOK NAME '(' ')' EOS
        { $$ = ast_name($2.str); }
    | KW_FUNCTION_TOK NAME '(' dummy_arg_list ')' EOS
        { $$ = ast_name($2.str); }
    | KW_FUNCTION_TOK NAME '(' ')' KW_RESULT_TOK '(' NAME ')' EOS
        { $$ = ast_name($2.str); /* TODO: store result name */ }
    | KW_FUNCTION_TOK NAME '(' dummy_arg_list ')' KW_RESULT_TOK '(' NAME ')' EOS
        { $$ = ast_name($2.str); /* TODO: store result name */ }
    | type_spec KW_FUNCTION_TOK NAME '(' ')' EOS
        { $$ = ast_name($3.str); }
    | type_spec KW_FUNCTION_TOK NAME '(' dummy_arg_list ')' EOS
        { $$ = ast_name($3.str); }
    | type_spec KW_FUNCTION_TOK NAME '(' ')' KW_RESULT_TOK '(' NAME ')' EOS
        { $$ = ast_name($3.str); }
    | type_spec KW_FUNCTION_TOK NAME '(' dummy_arg_list ')' KW_RESULT_TOK '(' NAME ')' EOS
        { $$ = ast_name($3.str); }
    /* Function with prefix (RECURSIVE/PURE/ELEMENTAL) */
    | function_prefix KW_FUNCTION_TOK NAME '(' ')' EOS
        { $$ = ast_name($3.str); }
    | function_prefix KW_FUNCTION_TOK NAME '(' dummy_arg_list ')' EOS
        { $$ = ast_name($3.str); }
    | function_prefix KW_FUNCTION_TOK NAME '(' ')' KW_RESULT_TOK '(' NAME ')' EOS
        { $$ = ast_name($3.str); }
    | function_prefix KW_FUNCTION_TOK NAME '(' dummy_arg_list ')' KW_RESULT_TOK '(' NAME ')' EOS
        { $$ = ast_name($3.str); }
    | function_prefix type_spec KW_FUNCTION_TOK NAME '(' ')' EOS
        { $$ = ast_name($4.str); }
    | function_prefix type_spec KW_FUNCTION_TOK NAME '(' dummy_arg_list ')' EOS
        { $$ = ast_name($4.str); }
    | function_prefix type_spec KW_FUNCTION_TOK NAME '(' ')' KW_RESULT_TOK '(' NAME ')' EOS
        { $$ = ast_name($4.str); }
    | function_prefix type_spec KW_FUNCTION_TOK NAME '(' dummy_arg_list ')' KW_RESULT_TOK '(' NAME ')' EOS
        { $$ = ast_name($4.str); }
    ;

function_prefix
    : KW_RECURSIVE_TOK
        { $$ = ast_attr_spec(ATTR_RECURSIVE, NULL); }
    | KW_PURE_TOK
        { $$ = ast_attr_spec(ATTR_PURE, NULL); }
    | KW_ELEMENTAL_TOK
        { $$ = ast_attr_spec(ATTR_ELEMENTAL, NULL); }
    ;

end_function_stmt
    : KW_END_TOK EOS
        { $$ = NULL; }
    | KW_END_TOK KW_FUNCTION_TOK EOS
        { $$ = NULL; }
    | KW_END_TOK KW_FUNCTION_TOK NAME EOS
        { $$ = NULL; }
    ;

/* ========== MODULE ========== */

module
    : module_stmt program_body end_module_stmt
        {
            AstNode *spec = $2.spec ? ast_spec_part($2.spec) : NULL;
            $$ = ast_module($1 ? ((AstNode*)$1)->data.name.id : NULL, spec, NULL);
        }
    | module_stmt program_body contains_part end_module_stmt
        {
            AstNode *spec = $2.spec ? ast_spec_part($2.spec) : NULL;
            $$ = ast_module($1 ? ((AstNode*)$1)->data.name.id : NULL, spec, $3->data.contains.subprograms);
        }
    ;

module_stmt
    : KW_MODULE_TOK NAME EOS
        { $$ = ast_name($2.str); }
    ;

end_module_stmt
    : KW_END_TOK EOS
        { $$ = NULL; }
    | KW_END_TOK KW_MODULE_TOK EOS
        { $$ = NULL; }
    | KW_END_TOK KW_MODULE_TOK NAME EOS
        { $$ = NULL; }
    ;

/* ========== CONTAINS (internal subprograms) ========== */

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
    : subroutine_subprogram
        { $$ = $1; }
    | function_subprogram
        { $$ = $1; }
    ;

/* ========== USE statement ========== */

use_stmt
    : KW_USE_TOK NAME EOS
        { $$ = ast_use_stmt($2.str, false, NULL); }
    | KW_USE_TOK NAME ',' rename_list EOS
        { $$ = ast_use_stmt($2.str, false, $4); }
    | KW_USE_TOK NAME ',' KW_ONLY_TOK ':' EOS
        { $$ = ast_use_stmt($2.str, true, NULL); }
    | KW_USE_TOK NAME ',' KW_ONLY_TOK ':' only_list EOS
        { $$ = ast_use_stmt($2.str, true, $6); }
    ;

rename_list
    : rename
        { $$ = ast_list_single($1); }
    | rename_list ',' rename
        { ast_list_append($1, $3); $$ = $1; }
    ;

rename
    : NAME ARROW NAME
        { $$ = ast_rename($1.str, $3.str); }
    ;

only_list
    : only
        { $$ = ast_list_single($1); }
    | only_list ',' only
        { ast_list_append($1, $3); $$ = $1; }
    ;

only
    : NAME
        { $$ = ast_name($1.str); }
    | NAME ARROW NAME
        { $$ = ast_rename($1.str, $3.str); }
    ;

/* ========== INTERFACE block ========== */

interface_block
    : interface_stmt interface_body end_interface_stmt
        { $$ = ast_interface_block($1, $2); }
    | interface_stmt end_interface_stmt
        { $$ = ast_interface_block($1, NULL); }
    ;

interface_stmt
    : KW_INTERFACE_TOK EOS
        { $$ = NULL; }
    | KW_INTERFACE_TOK NAME EOS
        { $$ = ast_generic_spec(GENERIC_NAME, $2.str); }
    | KW_INTERFACE_TOK KW_OPERATOR_TOK '(' defined_operator ')' EOS
        { $$ = $4; }
    | KW_INTERFACE_TOK KW_ASSIGNMENT_TOK '(' '=' ')' EOS
        { $$ = ast_generic_spec(GENERIC_ASSIGNMENT, NULL); }
    ;

/* Defined operators for INTERFACE OPERATOR */
defined_operator
    : '+' { $$ = ast_generic_spec(GENERIC_OPERATOR, "+"); }
    | '-' { $$ = ast_generic_spec(GENERIC_OPERATOR, "-"); }
    | '*' { $$ = ast_generic_spec(GENERIC_OPERATOR, "*"); }
    | '/' { $$ = ast_generic_spec(GENERIC_OPERATOR, "/"); }
    | STARSTAR { $$ = ast_generic_spec(GENERIC_OPERATOR, "**"); }
    | SLASHSLASH { $$ = ast_generic_spec(GENERIC_OPERATOR, "//"); }
    | OP_EQ { $$ = ast_generic_spec(GENERIC_OPERATOR, ".EQ."); }
    | OP_NE { $$ = ast_generic_spec(GENERIC_OPERATOR, ".NE."); }
    | OP_LT { $$ = ast_generic_spec(GENERIC_OPERATOR, ".LT."); }
    | OP_LE { $$ = ast_generic_spec(GENERIC_OPERATOR, ".LE."); }
    | OP_GT { $$ = ast_generic_spec(GENERIC_OPERATOR, ".GT."); }
    | OP_GE { $$ = ast_generic_spec(GENERIC_OPERATOR, ".GE."); }
    | OP_AND { $$ = ast_generic_spec(GENERIC_OPERATOR, ".AND."); }
    | OP_OR { $$ = ast_generic_spec(GENERIC_OPERATOR, ".OR."); }
    | OP_NOT { $$ = ast_generic_spec(GENERIC_OPERATOR, ".NOT."); }
    | OP_EQV { $$ = ast_generic_spec(GENERIC_OPERATOR, ".EQV."); }
    | OP_NEQV { $$ = ast_generic_spec(GENERIC_OPERATOR, ".NEQV."); }
    | DEFINED_OP { $$ = ast_generic_spec(GENERIC_OPERATOR, yylval.sval); }
    ;

interface_body
    : interface_spec
        { $$ = ast_list_single($1); }
    | interface_body interface_spec
        { ast_list_append($1, $2); $$ = $1; }
    ;

interface_spec
    : function_subprogram
        { $$ = $1; }
    | subroutine_subprogram
        { $$ = $1; }
    | module_procedure_stmt
        { $$ = $1; }
    ;

module_procedure_stmt
    : KW_MODULE_TOK KW_PROCEDURE_TOK name_list EOS
        { $$ = ast_procedure_stmt($3); }
    | KW_PROCEDURE_TOK name_list EOS
        { $$ = ast_procedure_stmt($2); }
    ;

name_list
    : NAME
        { $$ = ast_list_single(ast_name($1.str)); }
    | name_list ',' NAME
        { ast_list_append($1, ast_name($3.str)); $$ = $1; }
    ;

end_interface_stmt
    : KW_END_TOK KW_INTERFACE_TOK EOS
        { $$ = NULL; }
    | KW_END_TOK KW_INTERFACE_TOK NAME EOS
        { $$ = NULL; }
    ;

/* Program body gathers all specification and execution statements */
program_body
    : /* empty */
        { $$.spec = NULL; $$.exec = NULL; }
    | program_body type_declaration_stmt
        {
            if ($1.spec == NULL) $$.spec = ast_list_new();
            else $$.spec = $1.spec;
            ast_list_append($$.spec, $2);
            $$.exec = $1.exec;
        }
    | program_body implicit_stmt
        {
            if ($1.spec == NULL) $$.spec = ast_list_new();
            else $$.spec = $1.spec;
            ast_list_append($$.spec, $2);
            $$.exec = $1.exec;
        }
    | program_body parameter_stmt
        {
            if ($1.spec == NULL) $$.spec = ast_list_new();
            else $$.spec = $1.spec;
            ast_list_append($$.spec, $2);
            $$.exec = $1.exec;
        }
    | program_body use_stmt
        {
            if ($1.spec == NULL) $$.spec = ast_list_new();
            else $$.spec = $1.spec;
            ast_list_append($$.spec, $2);
            $$.exec = $1.exec;
        }
    | program_body assignment_stmt
        {
            $$.spec = $1.spec;
            if ($1.exec == NULL) $$.exec = ast_list_new();
            else $$.exec = $1.exec;
            ast_list_append($$.exec, $2);
        }
    | program_body if_construct
        {
            $$.spec = $1.spec;
            if ($1.exec == NULL) $$.exec = ast_list_new();
            else $$.exec = $1.exec;
            ast_list_append($$.exec, $2);
        }
    | program_body do_construct
        {
            $$.spec = $1.spec;
            if ($1.exec == NULL) $$.exec = ast_list_new();
            else $$.exec = $1.exec;
            ast_list_append($$.exec, $2);
        }
    | program_body print_stmt
        {
            $$.spec = $1.spec;
            if ($1.exec == NULL) $$.exec = ast_list_new();
            else $$.exec = $1.exec;
            ast_list_append($$.exec, $2);
        }
    | program_body call_stmt
        {
            $$.spec = $1.spec;
            if ($1.exec == NULL) $$.exec = ast_list_new();
            else $$.exec = $1.exec;
            ast_list_append($$.exec, $2);
        }
    | program_body if_stmt
        {
            $$.spec = $1.spec;
            if ($1.exec == NULL) $$.exec = ast_list_new();
            else $$.exec = $1.exec;
            ast_list_append($$.exec, $2);
        }
    | program_body simple_stmt
        {
            $$.spec = $1.spec;
            if ($1.exec == NULL) $$.exec = ast_list_new();
            else $$.exec = $1.exec;
            ast_list_append($$.exec, $2);
        }
    | program_body read_stmt
        {
            $$.spec = $1.spec;
            if ($1.exec == NULL) $$.exec = ast_list_new();
            else $$.exec = $1.exec;
            ast_list_append($$.exec, $2);
        }
    | program_body write_stmt
        {
            $$.spec = $1.spec;
            if ($1.exec == NULL) $$.exec = ast_list_new();
            else $$.exec = $1.exec;
            ast_list_append($$.exec, $2);
        }
    | program_body open_stmt
        {
            $$.spec = $1.spec;
            if ($1.exec == NULL) $$.exec = ast_list_new();
            else $$.exec = $1.exec;
            ast_list_append($$.exec, $2);
        }
    | program_body close_stmt
        {
            $$.spec = $1.spec;
            if ($1.exec == NULL) $$.exec = ast_list_new();
            else $$.exec = $1.exec;
            ast_list_append($$.exec, $2);
        }
    | program_body inquire_stmt
        {
            $$.spec = $1.spec;
            if ($1.exec == NULL) $$.exec = ast_list_new();
            else $$.exec = $1.exec;
            ast_list_append($$.exec, $2);
        }
    | program_body backspace_stmt
        {
            $$.spec = $1.spec;
            if ($1.exec == NULL) $$.exec = ast_list_new();
            else $$.exec = $1.exec;
            ast_list_append($$.exec, $2);
        }
    | program_body rewind_stmt
        {
            $$.spec = $1.spec;
            if ($1.exec == NULL) $$.exec = ast_list_new();
            else $$.exec = $1.exec;
            ast_list_append($$.exec, $2);
        }
    | program_body endfile_stmt
        {
            $$.spec = $1.spec;
            if ($1.exec == NULL) $$.exec = ast_list_new();
            else $$.exec = $1.exec;
            ast_list_append($$.exec, $2);
        }
    /* New control constructs */
    | program_body select_case_construct
        {
            $$.spec = $1.spec;
            if ($1.exec == NULL) $$.exec = ast_list_new();
            else $$.exec = $1.exec;
            ast_list_append($$.exec, $2);
        }
    | program_body where_construct
        {
            $$.spec = $1.spec;
            if ($1.exec == NULL) $$.exec = ast_list_new();
            else $$.exec = $1.exec;
            ast_list_append($$.exec, $2);
        }
    | program_body where_stmt
        {
            $$.spec = $1.spec;
            if ($1.exec == NULL) $$.exec = ast_list_new();
            else $$.exec = $1.exec;
            ast_list_append($$.exec, $2);
        }
    | program_body forall_construct
        {
            $$.spec = $1.spec;
            if ($1.exec == NULL) $$.exec = ast_list_new();
            else $$.exec = $1.exec;
            ast_list_append($$.exec, $2);
        }
    | program_body forall_stmt
        {
            $$.spec = $1.spec;
            if ($1.exec == NULL) $$.exec = ast_list_new();
            else $$.exec = $1.exec;
            ast_list_append($$.exec, $2);
        }
    | program_body goto_stmt
        {
            $$.spec = $1.spec;
            if ($1.exec == NULL) $$.exec = ast_list_new();
            else $$.exec = $1.exec;
            ast_list_append($$.exec, $2);
        }
    | program_body computed_goto_stmt
        {
            $$.spec = $1.spec;
            if ($1.exec == NULL) $$.exec = ast_list_new();
            else $$.exec = $1.exec;
            ast_list_append($$.exec, $2);
        }
    | program_body arithmetic_if_stmt
        {
            $$.spec = $1.spec;
            if ($1.exec == NULL) $$.exec = ast_list_new();
            else $$.exec = $1.exec;
            ast_list_append($$.exec, $2);
        }
    | program_body pause_stmt
        {
            $$.spec = $1.spec;
            if ($1.exec == NULL) $$.exec = ast_list_new();
            else $$.exec = $1.exec;
            ast_list_append($$.exec, $2);
        }
    | program_body assign_stmt
        {
            $$.spec = $1.spec;
            if ($1.exec == NULL) $$.exec = ast_list_new();
            else $$.exec = $1.exec;
            ast_list_append($$.exec, $2);
        }
    | program_body assigned_goto_stmt
        {
            $$.spec = $1.spec;
            if ($1.exec == NULL) $$.exec = ast_list_new();
            else $$.exec = $1.exec;
            ast_list_append($$.exec, $2);
        }
    | program_body pointer_assignment_stmt
        {
            $$.spec = $1.spec;
            if ($1.exec == NULL) $$.exec = ast_list_new();
            else $$.exec = $1.exec;
            ast_list_append($$.exec, $2);
        }
    | program_body allocate_stmt
        {
            $$.spec = $1.spec;
            if ($1.exec == NULL) $$.exec = ast_list_new();
            else $$.exec = $1.exec;
            ast_list_append($$.exec, $2);
        }
    | program_body deallocate_stmt
        {
            $$.spec = $1.spec;
            if ($1.exec == NULL) $$.exec = ast_list_new();
            else $$.exec = $1.exec;
            ast_list_append($$.exec, $2);
        }
    | program_body nullify_stmt
        {
            $$.spec = $1.spec;
            if ($1.exec == NULL) $$.exec = ast_list_new();
            else $$.exec = $1.exec;
            ast_list_append($$.exec, $2);
        }
    /* Specification statements */
    | program_body derived_type_def
        {
            if ($1.spec == NULL) $$.spec = ast_list_new();
            else $$.spec = $1.spec;
            ast_list_append($$.spec, $2);
            $$.exec = $1.exec;
        }
    | program_body data_stmt
        {
            if ($1.spec == NULL) $$.spec = ast_list_new();
            else $$.spec = $1.spec;
            ast_list_append($$.spec, $2);
            $$.exec = $1.exec;
        }
    | program_body common_stmt
        {
            if ($1.spec == NULL) $$.spec = ast_list_new();
            else $$.spec = $1.spec;
            ast_list_append($$.spec, $2);
            $$.exec = $1.exec;
        }
    | program_body equivalence_stmt
        {
            if ($1.spec == NULL) $$.spec = ast_list_new();
            else $$.spec = $1.spec;
            ast_list_append($$.spec, $2);
            $$.exec = $1.exec;
        }
    | program_body namelist_stmt
        {
            if ($1.spec == NULL) $$.spec = ast_list_new();
            else $$.spec = $1.spec;
            ast_list_append($$.spec, $2);
            $$.exec = $1.exec;
        }
    | program_body save_stmt
        {
            if ($1.spec == NULL) $$.spec = ast_list_new();
            else $$.spec = $1.spec;
            ast_list_append($$.spec, $2);
            $$.exec = $1.exec;
        }
    | program_body external_stmt
        {
            if ($1.spec == NULL) $$.spec = ast_list_new();
            else $$.spec = $1.spec;
            ast_list_append($$.spec, $2);
            $$.exec = $1.exec;
        }
    | program_body intrinsic_stmt
        {
            if ($1.spec == NULL) $$.spec = ast_list_new();
            else $$.spec = $1.spec;
            ast_list_append($$.spec, $2);
            $$.exec = $1.exec;
        }
    | program_body access_stmt
        {
            if ($1.spec == NULL) $$.spec = ast_list_new();
            else $$.spec = $1.spec;
            ast_list_append($$.spec, $2);
            $$.exec = $1.exec;
        }
    | program_body dimension_stmt
        {
            if ($1.spec == NULL) $$.spec = ast_list_new();
            else $$.spec = $1.spec;
            ast_list_append($$.spec, $2);
            $$.exec = $1.exec;
        }
    | program_body interface_block
        {
            if ($1.spec == NULL) $$.spec = ast_list_new();
            else $$.spec = $1.spec;
            ast_list_append($$.spec, $2);
            $$.exec = $1.exec;
        }
    | program_body entry_stmt
        {
            $$.spec = $1.spec;
            if ($1.exec == NULL) $$.exec = ast_list_new();
            else $$.exec = $1.exec;
            ast_list_append($$.exec, $2);
        }
    | program_body labeled_stmt
        {
            $$.spec = $1.spec;
            if ($1.exec == NULL) $$.exec = ast_list_new();
            else $$.exec = $1.exec;
            ast_list_append($$.exec, $2);
        }
    | program_body labeled_do_stmt
        {
            $$.spec = $1.spec;
            if ($1.exec == NULL) $$.exec = ast_list_new();
            else $$.exec = $1.exec;
            ast_list_append($$.exec, $2);
        }
    | program_body format_stmt
        {
            if ($1.spec == NULL) $$.spec = ast_list_new();
            else $$.spec = $1.spec;
            ast_list_append($$.spec, $2);
            $$.exec = $1.exec;
        }
    | program_body include_stmt
        {
            if ($1.spec == NULL) $$.spec = ast_list_new();
            else $$.spec = $1.spec;
            ast_list_append($$.spec, $2);
            $$.exec = $1.exec;
        }
    ;

simple_stmt
    : KW_CONTINUE_TOK EOS
        { $$ = ast_continue_stmt(); }
    | KW_CYCLE_TOK EOS
        { $$ = ast_cycle_stmt(NULL); }
    | KW_CYCLE_TOK NAME EOS
        { $$ = ast_cycle_stmt($2.str); }
    | KW_EXIT_TOK EOS
        { $$ = ast_exit_stmt(NULL); }
    | KW_EXIT_TOK NAME EOS
        { $$ = ast_exit_stmt($2.str); }
    | KW_RETURN_TOK EOS
        { $$ = ast_return_stmt(NULL); }
    | KW_RETURN_TOK expr EOS
        { $$ = ast_return_stmt($2); }
    | KW_STOP_TOK EOS
        { $$ = ast_stop_stmt(NULL); }
    | KW_STOP_TOK expr EOS
        { $$ = ast_stop_stmt($2); }

/* ========== Specification Part ========== */

specification_part
    : /* empty */
        { $$ = ast_spec_part(ast_list_new()); }
    | specification_part_list
        { $$ = ast_spec_part($1); }
    ;

specification_part_list
    : specification_stmt
        { $$ = ast_list_single($1); }
    | specification_part_list specification_stmt
        { ast_list_append($1, $2); $$ = $1; }
    ;

specification_stmt
    : type_declaration_stmt
        { $$ = $1; }
    | implicit_stmt
        { $$ = $1; }
    | parameter_stmt
        { $$ = $1; }
    | data_stmt
        { $$ = $1; }
    | common_stmt
        { $$ = $1; }
    | equivalence_stmt
        { $$ = $1; }
    | save_stmt
        { $$ = $1; }
    | use_stmt
        { $$ = $1; }
    ;

implicit_stmt
    : KW_IMPLICIT_TOK KW_NONE_TOK EOS
        { $$ = ast_implicit_none(); }
    | KW_IMPLICIT_TOK implicit_spec_list EOS
        { $$ = ast_stmt_list($2); }
    ;

implicit_spec_list
    : implicit_spec
        { $$ = ast_list_single($1); }
    | implicit_spec_list ',' implicit_spec
        { ast_list_append($1, $3); $$ = $1; }
    ;

/* IMPLICIT uses bare type names without kind selectors to avoid ambiguity
   with letter specs. The kind selector in IMPLICIT comes after the type name,
   e.g., IMPLICIT INTEGER*4 (I-N) or IMPLICIT INTEGER (KIND=4) (I-N) */
implicit_spec
    : implicit_type_name '(' letter_spec_list ')'
        { $$ = ast_implicit_stmt($1, $3); }
    | implicit_type_name '*' INT_LIT '(' letter_spec_list ')'
        { $$ = ast_implicit_stmt($1, $5); }
    ;

/* Type names for IMPLICIT - no kind selector in parentheses */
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
    | KW_TYPE_TOK '(' NAME ')'
        { $$ = ast_derived_type_spec($3.str); }
    ;

letter_spec_list
    : NAME
        { $$ = ast_list_single(ast_name($1.str)); }
    | NAME '-' NAME
        {
            AstList *list = ast_list_new();
            ast_list_append(list, ast_name($1.str));
            ast_list_append(list, ast_name($3.str));
            $$ = list;
        }
    | letter_spec_list ',' NAME
        { ast_list_append($1, ast_name($3.str)); $$ = $1; }
    | letter_spec_list ',' NAME '-' NAME
        {
            ast_list_append($1, ast_name($3.str));
            ast_list_append($1, ast_name($5.str));
            $$ = $1;
        }
    ;

/* PARAMETER (name = value, ...) - old-style Fortran 77 syntax */
parameter_stmt
    : KW_PARAMETER_TOK '(' parameter_def_list ')' EOS
        { $$ = ast_parameter_stmt($3); }
    ;

parameter_def_list
    : parameter_def
        { $$ = ast_list_single($1); }
    | parameter_def_list ',' parameter_def
        { ast_list_append($1, $3); $$ = $1; }
    ;

parameter_def
    : NAME '=' expr
        { $$ = ast_entity_decl($1.str, NULL, NULL, $3); }
    ;

/* ========== Type Declarations ========== */

type_declaration_stmt
    : type_spec COLONCOLON entity_decl_list EOS
        { $$ = ast_type_decl($1, NULL, $3); }
    | type_spec ',' attr_spec_list COLONCOLON entity_decl_list EOS
        { $$ = ast_type_decl($1, $3, $5); }
    | type_spec entity_decl_list EOS
        { $$ = ast_type_decl($1, NULL, $2); }
    ;

type_spec
    : intrinsic_type_spec
        { $$ = $1; }
    | KW_TYPE_TOK '(' NAME ')'
        { $$ = ast_derived_type_spec($3.str); }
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
    | '(' KW_LEN_TOK '=' expr ')'
        { $$ = ast_char_selector($4, NULL); }
    | '(' KW_LEN_TOK '=' expr ',' KW_KIND_TOK '=' expr ')'
        { $$ = ast_char_selector($4, $8); }
    | '*' INT_LIT
        { $$ = ast_char_selector(ast_int($2), NULL); }
    | '*' '(' '*' ')'
        { $$ = ast_char_selector(NULL, NULL); }  /* assumed length */
    ;

attr_spec_list
    : attr_spec
        { $$ = ast_list_single($1); }
    | attr_spec_list ',' attr_spec
        { ast_list_append($1, $3); $$ = $1; }
    ;

attr_spec
    : KW_PARAMETER_TOK
        { $$ = ast_attr_spec(ATTR_PARAMETER, NULL); }
    | KW_ALLOCATABLE_TOK
        { $$ = ast_attr_spec(ATTR_ALLOCATABLE, NULL); }
    | KW_POINTER_TOK
        { $$ = ast_attr_spec(ATTR_POINTER, NULL); }
    | KW_TARGET_TOK
        { $$ = ast_attr_spec(ATTR_TARGET, NULL); }
    | KW_SAVE_TOK
        { $$ = ast_attr_spec(ATTR_SAVE, NULL); }
    | KW_INTENT_TOK '(' KW_IN_TOK ')'
        { $$ = ast_attr_spec(ATTR_INTENT_IN, NULL); }
    | KW_INTENT_TOK '(' KW_OUT_TOK ')'
        { $$ = ast_attr_spec(ATTR_INTENT_OUT, NULL); }
    | KW_INTENT_TOK '(' KW_INOUT_TOK ')'
        { $$ = ast_attr_spec(ATTR_INTENT_INOUT, NULL); }
    | KW_OPTIONAL_TOK
        { $$ = ast_attr_spec(ATTR_OPTIONAL, NULL); }
    | KW_DIMENSION_TOK '(' section_subscript_list ')'
        { $$ = ast_attr_spec(ATTR_DIMENSION, ast_array_spec($3)); }
    ;

entity_decl_list
    : entity_decl
        { $$ = ast_list_single($1); }
    | entity_decl_list ',' entity_decl
        { ast_list_append($1, $3); $$ = $1; }
    ;

entity_decl
    : name
        { $$ = ast_entity_decl($1.str, NULL, NULL, NULL); }
    | name '(' section_subscript_list ')'
        { $$ = ast_entity_decl($1.str, ast_array_spec($3), NULL, NULL); }
    | name '=' expr
        { $$ = ast_entity_decl($1.str, NULL, NULL, $3); }
    | name '(' section_subscript_list ')' '=' expr
        { $$ = ast_entity_decl($1.str, ast_array_spec($3), NULL, $6); }
    ;

/* ========== Execution Part ========== */

execution_part
    : execution_part_list
        { $$ = ast_exec_part($1); }
    ;

execution_part_list
    : executable_stmt
        { $$ = ast_list_single($1); }
    | execution_part_list executable_stmt
        { ast_list_append($1, $2); $$ = $1; }
    ;

executable_construct
    : action_stmt
        { $$ = $1; }
    | if_construct
        { $$ = $1; }
    | do_construct
        { $$ = $1; }
    ;

executable_stmt
    : action_stmt
        { $$ = $1; }
    | if_construct
        { $$ = $1; }
    | do_construct
        { $$ = $1; }
    ;

action_stmt
    : assignment_stmt
        { $$ = $1; }
    | if_stmt
        { $$ = $1; }
    | print_stmt
        { $$ = $1; }
    | call_stmt
        { $$ = $1; }
    | KW_CONTINUE_TOK EOS
        { $$ = ast_continue_stmt(); }
    | KW_CYCLE_TOK EOS
        { $$ = ast_cycle_stmt(NULL); }
    | KW_CYCLE_TOK NAME EOS
        { $$ = ast_cycle_stmt($2.str); }
    | KW_EXIT_TOK EOS
        { $$ = ast_exit_stmt(NULL); }
    | KW_EXIT_TOK NAME EOS
        { $$ = ast_exit_stmt($2.str); }
    | KW_RETURN_TOK EOS
        { $$ = ast_return_stmt(NULL); }
    | KW_RETURN_TOK expr EOS
        { $$ = ast_return_stmt($2); }
    | KW_STOP_TOK EOS
        { $$ = ast_stop_stmt(NULL); }
    | KW_STOP_TOK expr EOS
        { $$ = ast_stop_stmt($2); }
    ;

assignment_stmt
    : designator '=' expr EOS
        { $$ = ast_assignment($1, $3); }
    ;

if_stmt
    : KW_IF_TOK '(' expr ')' action_stmt
        { $$ = ast_if_stmt($3, $5); }
    ;

print_stmt
    : KW_PRINT_TOK '*' EOS
        { $$ = ast_print_stmt(NULL, NULL); }
    | KW_PRINT_TOK '*' ',' actual_arg_list EOS
        { $$ = ast_print_stmt(NULL, $4); }
    | KW_PRINT_TOK CHAR_LIT EOS
        { $$ = ast_print_stmt(ast_string($2), NULL); }
    | KW_PRINT_TOK CHAR_LIT ',' actual_arg_list EOS
        { $$ = ast_print_stmt(ast_string($2), $4); }
    ;

call_stmt
    : KW_CALL_TOK NAME EOS
        { $$ = ast_call_stmt($2.str, NULL); }
    | KW_CALL_TOK NAME '(' ')' EOS
        { $$ = ast_call_stmt($2.str, NULL); }
    | KW_CALL_TOK NAME '(' actual_arg_list ')' EOS
        { $$ = ast_call_stmt($2.str, $4); }
    ;

/* ========== IF Construct ========== */

if_construct
    : if_then_stmt execution_part end_if_stmt
        { $$ = ast_if_construct(NULL, $1, $2, NULL, NULL); }
    | if_then_stmt execution_part else_stmt execution_part end_if_stmt
        { $$ = ast_if_construct(NULL, $1, $2, NULL, $4); }
    | if_then_stmt execution_part else_if_list end_if_stmt
        { $$ = ast_if_construct(NULL, $1, $2, $3, NULL); }
    | if_then_stmt execution_part else_if_list else_stmt execution_part end_if_stmt
        { $$ = ast_if_construct(NULL, $1, $2, $3, $5); }
    | NAME ':' if_then_stmt execution_part end_if_stmt
        { $$ = ast_if_construct($1.str, $3, $4, NULL, NULL); }
    | NAME ':' if_then_stmt execution_part else_stmt execution_part end_if_stmt
        { $$ = ast_if_construct($1.str, $3, $4, NULL, $6); }
    | NAME ':' if_then_stmt execution_part else_if_list end_if_stmt
        { $$ = ast_if_construct($1.str, $3, $4, $5, NULL); }
    | NAME ':' if_then_stmt execution_part else_if_list else_stmt execution_part end_if_stmt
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
        { $$ = NULL; }
    ;

end_if_stmt
    : KW_END_TOK KW_IF_TOK EOS
        { $$ = NULL; }
    | KW_ENDIF_TOK EOS
        { $$ = NULL; }
    | KW_END_TOK KW_IF_TOK NAME EOS
        { $$ = NULL; }
    | KW_ENDIF_TOK NAME EOS
        { $$ = NULL; }
    ;

/* ========== DO Construct ========== */

do_construct
    : do_stmt execution_part end_do_stmt
        { $$ = ast_do_construct(NULL, $1, $2); }
    | NAME ':' do_stmt execution_part end_do_stmt
        { $$ = ast_do_construct($1.str, $3, $4); }
    ;

do_stmt
    : KW_DO_TOK EOS
        { $$ = NULL; }  /* Infinite do */
    | KW_DO_TOK NAME '=' expr ',' expr EOS
        { $$ = ast_do_control($2.str, $4, $6, NULL); }
    | KW_DO_TOK NAME '=' expr ',' expr ',' expr EOS
        { $$ = ast_do_control($2.str, $4, $6, $8); }
    | KW_DO_TOK KW_WHILE_TOK '(' expr ')' EOS
        { $$ = ast_do_while($4); }
    ;

end_do_stmt
    : KW_END_TOK KW_DO_TOK EOS
        { $$ = NULL; }
    | KW_ENDDO_TOK EOS
        { $$ = NULL; }
    | KW_END_TOK KW_DO_TOK NAME EOS
        { $$ = NULL; }
    | KW_ENDDO_TOK NAME EOS
        { $$ = NULL; }
    ;

/* ========== Labeled DO Statement (F77 style) ========== */
/* F77 labeled DO loops: DO label var = start, end [, step]
   The terminal label identifies the last statement of the loop body. */
labeled_do_stmt
    : KW_DO_TOK INT_LIT NAME '=' expr ',' expr EOS
        { $$ = ast_do_control($3.str, $5, $7, NULL); }
    | KW_DO_TOK INT_LIT NAME '=' expr ',' expr ',' expr EOS
        { $$ = ast_do_control($3.str, $5, $7, $9); }
    | KW_DO_TOK INT_LIT ',' NAME '=' expr ',' expr EOS
        { $$ = ast_do_control($4.str, $6, $8, NULL); }
    | KW_DO_TOK INT_LIT ',' NAME '=' expr ',' expr ',' expr EOS
        { $$ = ast_do_control($4.str, $6, $8, $10); }
    ;

/* ========== Expressions ========== */

expr
    : or_expr
        { $$ = $1; }
    | expr OP_EQV or_expr
        { $$ = ast_binop(OP_EQV, $1, $3); }
    | expr OP_NEQV or_expr
        { $$ = ast_binop(OP_NEQV, $1, $3); }
    ;

or_expr
    : and_expr
        { $$ = $1; }
    | or_expr OP_OR and_expr
        { $$ = ast_binop(OP_OR, $1, $3); }
    ;

and_expr
    : not_expr
        { $$ = $1; }
    | and_expr OP_AND not_expr
        { $$ = ast_binop(OP_AND, $1, $3); }
    ;

not_expr
    : rel_expr
        { $$ = $1; }
    | OP_NOT not_expr
        { $$ = ast_unaryop(OP_NOT, $2); }
    ;

rel_expr
    : concat_expr
        { $$ = $1; }
    | rel_expr OP_EQ concat_expr
        { $$ = ast_binop(OP_EQ, $1, $3); }
    | rel_expr OP_NE concat_expr
        { $$ = ast_binop(OP_NE, $1, $3); }
    | rel_expr OP_LT concat_expr
        { $$ = ast_binop(OP_LT, $1, $3); }
    | rel_expr OP_LE concat_expr
        { $$ = ast_binop(OP_LE, $1, $3); }
    | rel_expr OP_GT concat_expr
        { $$ = ast_binop(OP_GT, $1, $3); }
    | rel_expr OP_GE concat_expr
        { $$ = ast_binop(OP_GE, $1, $3); }
    | rel_expr EQEQ concat_expr
        { $$ = ast_binop(OP_EQ, $1, $3); }
    | rel_expr SLASHEQ concat_expr
        { $$ = ast_binop(OP_NE, $1, $3); }
    | rel_expr '<' concat_expr
        { $$ = ast_binop(OP_LT, $1, $3); }
    | rel_expr '>' concat_expr
        { $$ = ast_binop(OP_GT, $1, $3); }
    | rel_expr LTEQ concat_expr
        { $$ = ast_binop(OP_LE, $1, $3); }
    | rel_expr GTEQ concat_expr
        { $$ = ast_binop(OP_GE, $1, $3); }
    ;

concat_expr
    : add_expr
        { $$ = $1; }
    | concat_expr SLASHSLASH add_expr
        { $$ = ast_binop(OP_CONCAT, $1, $3); }
    ;

add_expr
    : mult_expr
        { $$ = $1; }
    | add_expr '+' mult_expr
        { $$ = ast_binop(OP_ADD, $1, $3); }
    | add_expr '-' mult_expr
        { $$ = ast_binop(OP_SUB, $1, $3); }
    ;

mult_expr
    : power_expr
        { $$ = $1; }
    | mult_expr '*' power_expr
        { $$ = ast_binop(OP_MUL, $1, $3); }
    | mult_expr '/' power_expr
        { $$ = ast_binop(OP_DIV, $1, $3); }
    ;

power_expr
    : unary_expr
        { $$ = $1; }
    | primary STARSTAR power_expr
        { $$ = ast_binop(OP_POWER, $1, $3); }
    ;

unary_expr
    : primary
        { $$ = $1; }
    | '+' unary_expr %prec UPLUS
        { $$ = ast_unaryop(OP_POS, $2); }
    | '-' unary_expr %prec UMINUS
        { $$ = ast_unaryop(OP_NEG, $2); }
    ;

primary
    : INT_LIT
        { $$ = ast_int($1); }
    | REAL_LIT
        { $$ = ast_real($1); }
    | CHAR_LIT
        { $$ = ast_string($1); }
    | BOZ_LIT
        { $$ = ast_boz($1[0], $1 + 2); }
    | OP_TRUE
        { $$ = ast_logical(1); }
    | OP_FALSE
        { $$ = ast_logical(0); }
    | designator
        { $$ = $1; }
    | '(' expr ')'
        { $$ = ast_paren_expr($2); }
    | '(' expr ',' expr ')'
        { $$ = ast_complex(0, 0); /* Complex literal - values computed at runtime */ }
    | LPAREN_SLASH expr_list SLASH_RPAREN
        { $$ = ast_array_constructor($2); }
    | LPAREN_SLASH SLASH_RPAREN
        { $$ = ast_array_constructor(NULL); }  /* empty array */
    | ac_implied_do
        { $$ = $1; }
    ;

designator
    : name
        { $$ = ast_name($1.str); }
    | array_section
        { $$ = $1; }
    | substring_ref
        { $$ = $1; }
    | function_reference
        { $$ = $1; }
    | designator '%' name
        { $$ = ast_member_access($1, $3.str); }
    | designator '%' name '(' section_subscript_list ')'
        { $$ = ast_designator(ast_member_access($1, $3.str), $5); }
    ;

array_section
    : name '(' section_subscript_list ')'
        { $$ = ast_designator(ast_name($1.str), $3); }
    ;

substring_ref
    : name '(' expr ':' expr ')'
        { $$ = ast_substring(ast_name($1.str), $3, $5); }
    | name '(' ':' expr ')'
        { $$ = ast_substring(ast_name($1.str), NULL, $4); }
    | name '(' expr ':' ')'
        { $$ = ast_substring(ast_name($1.str), $3, NULL); }
    ;

function_reference
    : name '(' actual_arg_list ')'
        { $$ = ast_designator(ast_name($1.str), $3); }
    ;

section_subscript_list
    : section_subscript
        { $$ = ast_list_single($1); }
    | section_subscript_list ',' section_subscript
        { ast_list_append($1, $3); $$ = $1; }
    ;

section_subscript
    : expr
        { $$ = $1; }
    | expr ':' expr
        { $$ = ast_section_subscript($1, $3, NULL); }
    | expr ':' expr ':' expr
        { $$ = ast_section_subscript($1, $3, $5); }
    | ':' expr
        { $$ = ast_section_subscript(NULL, $2, NULL); }
    | expr ':'
        { $$ = ast_section_subscript($1, NULL, NULL); }
    | ':'
        { $$ = ast_section_subscript(NULL, NULL, NULL); }
    | '*'
        { $$ = ast_name("*"); }  /* assumed-size array */
    ;

actual_arg_list
    : actual_arg
        { $$ = ast_list_single($1); }
    | actual_arg_list ',' actual_arg
        { ast_list_append($1, $3); $$ = $1; }
    ;

actual_arg
    : expr
        { $$ = ast_actual_arg(NULL, $1); }
    | NAME '=' expr
        { $$ = ast_actual_arg($1.str, $3); }
    | '*' INT_LIT
        { $$ = ast_actual_arg("*", ast_int($2)); }  /* Alternate return label */
    ;

/* ========== Array Constructor Support ========== */

/* Simple expression list for array constructors */
expr_list
    : expr
        { $$ = ast_list_single($1); }
    | expr_list ',' expr
        { ast_list_append($1, $3); $$ = $1; }
    ;

/* Do-specification: var = start, end [, step] */
do_spec
    : NAME '=' expr ',' expr
        { $$ = ast_do_control($1.str, $3, $5, NULL); }
    | NAME '=' expr ',' expr ',' expr
        { $$ = ast_do_control($1.str, $3, $5, $7); }
    ;

/* Implied-do is part of PRIMARY (expression hierarchy).
   Pattern: ( expr [, expr] , do-spec ) */
ac_implied_do
    : '(' expr ',' do_spec ')'
        { $$ = ast_implied_do(ast_list_single($2),
            ((AstNode*)$4)->data.do_control.var,
            ((AstNode*)$4)->data.do_control.start,
            ((AstNode*)$4)->data.do_control.end,
            ((AstNode*)$4)->data.do_control.stride); }
    | '(' expr ',' expr ',' do_spec ')'
        { AstList *list = ast_list_single($2);
          ast_list_append(list, $4);
          $$ = ast_implied_do(list,
            ((AstNode*)$6)->data.do_control.var,
            ((AstNode*)$6)->data.do_control.start,
            ((AstNode*)$6)->data.do_control.end,
            ((AstNode*)$6)->data.do_control.stride); }
    ;

/* ========== I/O Statements ========== */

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
    ;

backspace_stmt
    : KW_BACKSPACE_TOK expr EOS
        { $$ = ast_io_stmt(AST_BACKSPACE_STMT, ast_list_single($2), NULL); }
    | KW_BACKSPACE_TOK '(' io_control_list ')' EOS
        { $$ = ast_io_stmt(AST_BACKSPACE_STMT, $3, NULL); }
    ;

rewind_stmt
    : KW_REWIND_TOK expr EOS
        { $$ = ast_io_stmt(AST_REWIND_STMT, ast_list_single($2), NULL); }
    | KW_REWIND_TOK '(' io_control_list ')' EOS
        { $$ = ast_io_stmt(AST_REWIND_STMT, $3, NULL); }
    ;

endfile_stmt
    : KW_ENDFILE_TOK expr EOS
        { $$ = ast_io_stmt(AST_ENDFILE_STMT, ast_list_single($2), NULL); }
    | KW_ENDFILE_TOK '(' io_control_list ')' EOS
        { $$ = ast_io_stmt(AST_ENDFILE_STMT, $3, NULL); }
    ;

io_control_list
    : io_control_spec
        { $$ = ast_list_single($1); }
    | io_control_list ',' io_control_spec
        { ast_list_append($1, $3); $$ = $1; }
    ;

io_control_spec
    : expr
        { $$ = ast_io_control(NULL, $1); }
    | '*'
        { $$ = ast_io_control(NULL, NULL); }
    | NAME '=' expr
        { $$ = ast_io_control($1.str, $3); }
    | NAME '=' '*'
        { $$ = ast_io_control($1.str, NULL); }
    | NAME '=' CHAR_LIT
        { $$ = ast_io_control($1.str, ast_string($3)); }
    ;

io_item_list
    : io_item
        { $$ = ast_list_single($1); }
    | io_item_list ',' io_item
        { ast_list_append($1, $3); $$ = $1; }
    ;

io_item
    : expr
        { $$ = $1; }
    | io_implied_do
        { $$ = $1; }
    ;

io_implied_do
    : '(' io_item_list ',' NAME '=' expr ',' expr ')'
        { $$ = ast_io_implied_do($2, $4.str, $6, $8, NULL); }
    | '(' io_item_list ',' NAME '=' expr ',' expr ',' expr ')'
        { $$ = ast_io_implied_do($2, $4.str, $6, $8, $10); }
    ;

/* ========== SELECT CASE Construct ========== */

select_case_construct
    : select_case_stmt case_block_list end_select_stmt
        { $$ = ast_select_case(NULL, $1, $2); }
    | NAME ':' select_case_stmt case_block_list end_select_stmt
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
    : case_selector
        { $$ = ast_list_single($1); }
    | case_selector_list ',' case_selector
        { ast_list_append($1, $3); $$ = $1; }
    ;

case_selector
    : expr
        { $$ = $1; }
    | expr ':'
        { $$ = ast_section_subscript($1, NULL, NULL); }
    | ':' expr
        { $$ = ast_section_subscript(NULL, $2, NULL); }
    | expr ':' expr
        { $$ = ast_section_subscript($1, $3, NULL); }
    ;

end_select_stmt
    : KW_END_TOK KW_SELECT_TOK EOS
        { $$ = NULL; }
    | KW_ENDSELECT_TOK EOS
        { $$ = NULL; }
    | KW_END_TOK KW_SELECT_TOK NAME EOS
        { $$ = NULL; }
    | KW_ENDSELECT_TOK NAME EOS
        { $$ = NULL; }
    ;

/* ========== WHERE Construct ========== */

where_construct
    : where_construct_stmt where_body_list end_where_stmt
        { $$ = ast_where_construct($1, ast_stmt_list($2), NULL, NULL); }
    | where_construct_stmt where_body_list elsewhere_stmt where_body_list end_where_stmt
        { $$ = ast_where_construct($1, ast_stmt_list($2), NULL, ast_stmt_list($4)); }
    | where_construct_stmt where_body_list masked_elsewhere_list end_where_stmt
        { $$ = ast_where_construct($1, ast_stmt_list($2), $3, NULL); }
    | where_construct_stmt where_body_list masked_elsewhere_list elsewhere_stmt where_body_list end_where_stmt
        { $$ = ast_where_construct($1, ast_stmt_list($2), $3, ast_stmt_list($5)); }
    ;

where_construct_stmt
    : KW_WHERE_TOK '(' expr ')' EOS
        { $$ = $3; }
    ;

where_body_list
    : assignment_stmt
        { $$ = ast_list_single($1); }
    | where_body_list assignment_stmt
        { ast_list_append($1, $2); $$ = $1; }
    ;

masked_elsewhere_list
    : elsewhere_stmt where_body_list
        { $$ = ast_list_single(ast_elsewhere_block($1, ast_stmt_list($2))); }
    | masked_elsewhere_list elsewhere_stmt where_body_list
        { ast_list_append($1, ast_elsewhere_block($2, ast_stmt_list($3))); $$ = $1; }
    ;

elsewhere_stmt
    : KW_ELSEWHERE_TOK EOS
        { $$ = NULL; }
    | KW_ELSEWHERE_TOK '(' expr ')' EOS
        { $$ = $3; }
    ;

end_where_stmt
    : KW_END_TOK KW_WHERE_TOK EOS
        { $$ = NULL; }
    | KW_ENDWHERE_TOK EOS
        { $$ = NULL; }
    ;

where_stmt
    : KW_WHERE_TOK '(' expr ')' assignment_stmt
        { $$ = ast_where_stmt($3, $5); }
    ;

/* ========== FORALL Construct ========== */

forall_construct
    : forall_construct_stmt forall_body_list end_forall_stmt
        { $$ = ast_forall_construct((AstList*)$1, NULL, ast_stmt_list($2)); }
    ;

forall_construct_stmt
    : KW_FORALL_TOK '(' forall_triplet_list ')' EOS
        { $$ = (AstNode*)$3; }
    | KW_FORALL_TOK '(' forall_triplet_list ',' expr ')' EOS
        { $$ = (AstNode*)$3; /* TODO: store mask */ }
    ;

forall_triplet_list
    : forall_triplet
        { $$ = ast_list_single($1); }
    | forall_triplet_list ',' forall_triplet
        { ast_list_append($1, $3); $$ = $1; }
    ;

forall_triplet
    : NAME '=' expr ':' expr
        { $$ = ast_forall_triplet($1.str, $3, $5, NULL); }
    | NAME '=' expr ':' expr ':' expr
        { $$ = ast_forall_triplet($1.str, $3, $5, $7); }
    ;

forall_body_list
    : assignment_stmt
        { $$ = ast_list_single($1); }
    | forall_body_list assignment_stmt
        { ast_list_append($1, $2); $$ = $1; }
    | pointer_assignment_stmt
        { $$ = ast_list_single($1); }
    | forall_body_list pointer_assignment_stmt
        { ast_list_append($1, $2); $$ = $1; }
    | where_stmt
        { $$ = ast_list_single($1); }
    | forall_body_list where_stmt
        { ast_list_append($1, $2); $$ = $1; }
    ;

end_forall_stmt
    : KW_END_TOK KW_FORALL_TOK EOS
        { $$ = NULL; }
    | KW_ENDFORALL_TOK EOS
        { $$ = NULL; }
    ;

forall_stmt
    : KW_FORALL_TOK '(' forall_triplet_list ')' assignment_stmt
        { $$ = ast_forall_stmt($3, NULL, $5); }
    | KW_FORALL_TOK '(' forall_triplet_list ',' expr ')' assignment_stmt
        { $$ = ast_forall_stmt($3, $5, $7); }
    ;

/* ========== GOTO Statements ========== */

goto_stmt
    : KW_GOTO_TOK INT_LIT EOS
        { $$ = ast_goto_stmt($2); }
    | KW_GO_TOK KW_TO_TOK INT_LIT EOS
        { $$ = ast_goto_stmt($3); }
    ;

computed_goto_stmt
    : KW_GOTO_TOK '(' label_list ')' expr EOS
        { $$ = ast_computed_goto($3, $5); }
    | KW_GOTO_TOK '(' label_list ')' ',' expr EOS
        { $$ = ast_computed_goto($3, $6); }
    ;

label_list
    : INT_LIT
        { $$ = ast_list_single(ast_int($1)); }
    | label_list ',' INT_LIT
        { ast_list_append($1, ast_int($3)); $$ = $1; }
    ;

arithmetic_if_stmt
    : KW_IF_TOK '(' expr ')' INT_LIT ',' INT_LIT ',' INT_LIT EOS
        { $$ = ast_arithmetic_if($3, $5, $7, $9); }
    ;

pause_stmt
    : KW_PAUSE_TOK EOS
        { $$ = ast_pause_stmt(NULL); }
    | KW_PAUSE_TOK expr EOS
        { $$ = ast_pause_stmt($2); }
    ;

/* ASSIGN statement - assigns a label to an integer variable (legacy F77) */
assign_stmt
    : KW_ASSIGN_TOK INT_LIT KW_TO_TOK NAME EOS
        { $$ = ast_assignment(ast_name($4.str), ast_int($2)); }
    ;

/* Assigned GOTO - jumps to label stored in variable (legacy F77) */
assigned_goto_stmt
    : KW_GOTO_TOK NAME EOS
        { $$ = ast_goto_assigned($2.str, NULL); }
    | KW_GO_TOK KW_TO_TOK NAME EOS
        { $$ = ast_goto_assigned($3.str, NULL); }
    | KW_GOTO_TOK NAME '(' label_list ')' EOS
        { $$ = ast_goto_assigned($2.str, $4); }
    | KW_GO_TOK KW_TO_TOK NAME '(' label_list ')' EOS
        { $$ = ast_goto_assigned($3.str, $5); }
    | KW_GOTO_TOK NAME ',' '(' label_list ')' EOS
        { $$ = ast_goto_assigned($2.str, $5); }
    | KW_GO_TOK KW_TO_TOK NAME ',' '(' label_list ')' EOS
        { $$ = ast_goto_assigned($3.str, $6); }
    ;

/* Labeled statement (for GOTO targets) */
labeled_stmt
    : INT_LIT simple_stmt
        { $$ = ast_labeled_stmt($1, $2); }
    | INT_LIT assignment_stmt
        { $$ = ast_labeled_stmt($1, $2); }
    | INT_LIT if_stmt
        { $$ = ast_labeled_stmt($1, $2); }
    | INT_LIT call_stmt
        { $$ = ast_labeled_stmt($1, $2); }
    | INT_LIT print_stmt
        { $$ = ast_labeled_stmt($1, $2); }
    | INT_LIT goto_stmt
        { $$ = ast_labeled_stmt($1, $2); }
    ;

/* ========== Derived Type Definition ========== */

derived_type_def
    : derived_type_stmt component_def_list end_type_stmt
        { $$ = ast_derived_type_def($1 ? ((AstNode*)$1)->data.name.id : NULL, $2); }
    | derived_type_stmt KW_SEQUENCE_TOK EOS component_def_list end_type_stmt
        { $$ = ast_derived_type_def($1 ? ((AstNode*)$1)->data.name.id : NULL, $4); }
    | derived_type_stmt KW_PRIVATE_TOK EOS component_def_list end_type_stmt
        { $$ = ast_derived_type_def($1 ? ((AstNode*)$1)->data.name.id : NULL, $4); }
    ;

derived_type_stmt
    : KW_TYPE_TOK NAME EOS
        { $$ = ast_name($2.str); }
    | KW_TYPE_TOK COLONCOLON NAME EOS
        { $$ = ast_name($3.str); }
    | KW_TYPE_TOK ',' KW_PUBLIC_TOK COLONCOLON NAME EOS
        { $$ = ast_name($5.str); }
    | KW_TYPE_TOK ',' KW_PRIVATE_TOK COLONCOLON NAME EOS
        { $$ = ast_name($5.str); }
    ;

component_def_list
    : component_def
        { $$ = ast_list_single($1); }
    | component_def_list component_def
        { ast_list_append($1, $2); $$ = $1; }
    ;

component_def
    : type_spec COLONCOLON entity_decl_list EOS
        { $$ = ast_component_def($1, NULL, $3); }
    | type_spec ',' attr_spec_list COLONCOLON entity_decl_list EOS
        { $$ = ast_component_def($1, $3, $5); }
    ;

end_type_stmt
    : KW_END_TOK KW_TYPE_TOK EOS
        { $$ = NULL; }
    | KW_END_TOK KW_TYPE_TOK NAME EOS
        { $$ = NULL; }
    ;

/* ========== DATA Statement ========== */

data_stmt
    : KW_DATA_TOK data_stmt_set_list EOS
        { $$ = ast_data_stmt($2); }
    ;

data_stmt_set_list
    : data_stmt_set
        { $$ = ast_list_single($1); }
    | data_stmt_set_list data_stmt_set
        { ast_list_append($1, $2); $$ = $1; }
    | data_stmt_set_list ',' data_stmt_set
        { ast_list_append($1, $3); $$ = $1; }
    ;

data_stmt_set
    : data_object_list '/' data_value_list '/'
        { $$ = ast_entity_decl(NULL, (AstNode*)$1, NULL, (AstNode*)$3); }
    ;

data_object_list
    : data_object
        { $$ = ast_list_single($1); }
    | data_object_list ',' data_object
        { ast_list_append($1, $3); $$ = $1; }
    ;

data_object
    : NAME
        { $$ = ast_name($1.str); }
    | NAME '(' section_subscript_list ')'
        { $$ = ast_designator(ast_name($1.str), $3); }
    | '(' data_object_list ',' NAME '=' expr ',' expr ')'
        { $$ = ast_implied_do($2, $4.str, $6, $8, NULL); }
    | '(' data_object_list ',' NAME '=' expr ',' expr ',' expr ')'
        { $$ = ast_implied_do($2, $4.str, $6, $8, $10); }
    ;

data_value_list
    : data_value
        { $$ = ast_list_single($1); }
    | data_value_list ',' data_value
        { ast_list_append($1, $3); $$ = $1; }
    ;

/* data_literal: Values allowed in DATA statements (no division operator to avoid '/' conflict) */
data_literal
    : INT_LIT
        { $$ = ast_int($1); }
    | REAL_LIT
        { $$ = ast_real($1); }
    | CHAR_LIT
        { $$ = ast_string($1); }
    | BOZ_LIT
        { $$ = ast_boz($1[0], $1 + 2); }
    | OP_TRUE
        { $$ = ast_logical(1); }
    | OP_FALSE
        { $$ = ast_logical(0); }
    | name
        { $$ = ast_name($1.str); }
    | '(' REAL_LIT ',' REAL_LIT ')'
        { $$ = ast_complex($2, $4); }
    | '-' INT_LIT
        { $$ = ast_unaryop(OP_NEG, ast_int($2)); }
    | '-' REAL_LIT
        { $$ = ast_unaryop(OP_NEG, ast_real($2)); }
    | '+' INT_LIT
        { $$ = ast_unaryop(OP_POS, ast_int($2)); }
    | '+' REAL_LIT
        { $$ = ast_unaryop(OP_POS, ast_real($2)); }
    ;

data_value
    : data_literal
        { $$ = $1; }
    | INT_LIT '*' data_literal
        { $$ = ast_binop(OP_MUL, ast_int($1), $3); }
    ;

/* ========== COMMON Statement ========== */

common_stmt
    : KW_COMMON_TOK common_block_list EOS
        { $$ = ast_common_stmt($2); }
    ;

common_block_list
    : common_block
        { $$ = ast_list_single($1); }
    | common_block_list common_block
        { ast_list_append($1, $2); $$ = $1; }
    ;

common_block
    : '/' NAME '/' common_object_list
        { $$ = ast_common_block($2.str, $4); }
    | '/' '/' common_object_list
        { $$ = ast_common_block(NULL, $3); }
    | common_object_list
        { $$ = ast_common_block(NULL, $1); }
    ;

common_object_list
    : designator
        { $$ = ast_list_single($1); }
    | common_object_list ',' designator
        { ast_list_append($1, $3); $$ = $1; }
    ;

/* ========== EQUIVALENCE Statement ========== */

equivalence_stmt
    : KW_EQUIVALENCE_TOK equivalence_set_list EOS
        { $$ = ast_equivalence_stmt($2); }
    ;

equivalence_set_list
    : equivalence_set
        { $$ = ast_list_single($1); }
    | equivalence_set_list ',' equivalence_set
        { ast_list_append($1, $3); $$ = $1; }
    ;

equivalence_set
    : '(' common_object_list ')'
        { $$ = ast_stmt_list($2); }
    ;

/* ========== NAMELIST Statement ========== */

namelist_stmt
    : KW_NAMELIST_TOK namelist_group_list EOS
        { $$ = ast_namelist_stmt($2); }
    ;

namelist_group_list
    : namelist_group
        { $$ = ast_list_single($1); }
    | namelist_group_list namelist_group
        { ast_list_append($1, $2); $$ = $1; }
    ;

namelist_group
    : '/' NAME '/' name_list
        { $$ = ast_common_block($2.str, $4); }
    ;

/* ========== Other Specification Statements ========== */

save_stmt
    : KW_SAVE_TOK EOS
        { $$ = ast_save_stmt(NULL); }
    | KW_SAVE_TOK name_list EOS
        { $$ = ast_save_stmt($2); }
    | KW_SAVE_TOK '/' NAME '/' EOS
        { $$ = ast_save_stmt(ast_list_single(ast_name($3.str))); }
    ;

external_stmt
    : KW_EXTERNAL_TOK name_list EOS
        { $$ = ast_external_stmt($2); }
    ;

intrinsic_stmt
    : KW_INTRINSIC_TOK name_list EOS
        { $$ = ast_intrinsic_stmt($2); }
    ;

dimension_stmt
    : KW_DIMENSION_TOK dimension_decl_list EOS
        { $$ = ast_type_decl(NULL, ast_list_single(ast_attr_spec(ATTR_DIMENSION, NULL)), $2); }
    | KW_DIMENSION_TOK COLONCOLON dimension_decl_list EOS
        { $$ = ast_type_decl(NULL, ast_list_single(ast_attr_spec(ATTR_DIMENSION, NULL)), $3); }
    ;

dimension_decl_list
    : dimension_decl
        { $$ = ast_list_single($1); }
    | dimension_decl_list ',' dimension_decl
        { ast_list_append($1, $3); $$ = $1; }
    ;

dimension_decl
    : NAME '(' section_subscript_list ')'
        { $$ = ast_entity_decl($1.str, ast_array_spec($3), NULL, NULL); }
    ;

access_stmt
    : KW_PUBLIC_TOK EOS
        { $$ = ast_access_stmt(true, NULL); }
    | KW_PUBLIC_TOK name_list EOS
        { $$ = ast_access_stmt(true, $2); }
    | KW_PUBLIC_TOK COLONCOLON name_list EOS
        { $$ = ast_access_stmt(true, $3); }
    | KW_PRIVATE_TOK EOS
        { $$ = ast_access_stmt(false, NULL); }
    | KW_PRIVATE_TOK name_list EOS
        { $$ = ast_access_stmt(false, $2); }
    | KW_PRIVATE_TOK COLONCOLON name_list EOS
        { $$ = ast_access_stmt(false, $3); }
    ;

/* ========== Allocation Statements ========== */

allocate_stmt
    : KW_ALLOCATE_TOK '(' allocation_list ')' EOS
        { $$ = ast_allocate_stmt($3, NULL); }
    | KW_ALLOCATE_TOK '(' allocation_list ',' KW_STAT_TOK '=' NAME ')' EOS
        { $$ = ast_allocate_stmt($3, ast_name($7.str)); }
    ;

allocation_list
    : allocation
        { $$ = ast_list_single($1); }
    | allocation_list ',' allocation
        { ast_list_append($1, $3); $$ = $1; }
    ;

allocation
    : NAME
        { $$ = ast_name($1.str); }
    | NAME '(' section_subscript_list ')'
        { $$ = ast_designator(ast_name($1.str), $3); }
    ;

deallocate_stmt
    : KW_DEALLOCATE_TOK '(' name_list ')' EOS
        { $$ = ast_deallocate_stmt($3, NULL); }
    | KW_DEALLOCATE_TOK '(' name_list ',' KW_STAT_TOK '=' NAME ')' EOS
        { $$ = ast_deallocate_stmt($3, ast_name($7.str)); }
    ;

nullify_stmt
    : KW_NULLIFY_TOK '(' name_list ')' EOS
        { $$ = ast_nullify_stmt($3); }
    ;

pointer_assignment_stmt
    : designator ARROW expr EOS
        { $$ = ast_pointer_assignment($1, $3); }
    ;

/* ========== BLOCK DATA ========== */

block_data
    : block_data_stmt specification_part end_block_data_stmt
        { $$ = ast_block_data($1 ? ((AstNode*)$1)->data.name.id : NULL, $2); }
    ;

block_data_stmt
    : KW_BLOCK_TOK KW_DATA_TOK EOS
        { $$ = NULL; }
    | KW_BLOCK_TOK KW_DATA_TOK NAME EOS
        { $$ = ast_name($3.str); }
    ;

end_block_data_stmt
    : KW_END_TOK EOS
        { $$ = NULL; }
    | KW_END_TOK KW_BLOCK_TOK KW_DATA_TOK EOS
        { $$ = NULL; }
    | KW_END_TOK KW_BLOCK_TOK KW_DATA_TOK NAME EOS
        { $$ = NULL; }
    ;

/* ========== ENTRY Statement ========== */

entry_stmt
    : KW_ENTRY_TOK NAME EOS
        { $$ = ast_entry_stmt($2.str, NULL, NULL); }
    | KW_ENTRY_TOK NAME '(' ')' EOS
        { $$ = ast_entry_stmt($2.str, NULL, NULL); }
    | KW_ENTRY_TOK NAME '(' dummy_arg_list ')' EOS
        { $$ = ast_entry_stmt($2.str, $4, NULL); }
    | KW_ENTRY_TOK NAME '(' dummy_arg_list ')' KW_RESULT_TOK '(' NAME ')' EOS
        { $$ = ast_entry_stmt($2.str, $4, $8.str); }
    ;

/* ========== FORMAT Statement ========== */
/* Note: FORMAT edit descriptors (I5, F10.3, etc.) are not fully parsed.
   This accepts empty format or string literal format specs. */

format_stmt
    : INT_LIT KW_FORMAT_TOK '(' ')' EOS
        { $$ = ast_format_stmt($1, ""); }
    | INT_LIT KW_FORMAT_TOK '(' CHAR_LIT ')' EOS
        { $$ = ast_format_stmt($1, $4); }
    ;

/* ========== INCLUDE Statement ========== */
include_stmt
    : KW_INCLUDE_TOK CHAR_LIT EOS
        { $$ = ast_include_stmt($2); }
    ;

%%
