/*
 * ast.h - Fortran 90 (ISO/IEC 1539:1991) Abstract Syntax Tree definitions
 */

#ifndef FORTRAN_AST_H
#define FORTRAN_AST_H

#include <stdbool.h>
#include <stdio.h>
#include <stdlib.h>

extern int lex_lineno;
extern const char *lex_filename;

typedef struct AstNode AstNode;
typedef struct AstList AstList;

/* ========== Intrinsic Type Kinds ========== */

typedef enum {
    TYPE_INTEGER,
    TYPE_REAL,
    TYPE_DOUBLE,
    TYPE_COMPLEX,
    TYPE_CHARACTER,
    TYPE_LOGICAL
} IntrinsicTypeKind;

/* ========== Attribute Kinds ========== */

typedef enum {
    ATTR_PARAMETER,
    ATTR_ALLOCATABLE,
    ATTR_POINTER,
    ATTR_TARGET,
    ATTR_SAVE,
    ATTR_INTENT_IN,
    ATTR_INTENT_OUT,
    ATTR_INTENT_INOUT,
    ATTR_OPTIONAL,
    ATTR_DIMENSION,
    ATTR_EXTERNAL,
    ATTR_INTRINSIC,
    ATTR_PRIVATE,
    ATTR_PUBLIC,
    ATTR_RECURSIVE
} AttributeKind;

/* ========== Generic Interface Kinds ========== */

typedef enum {
    GENERIC_NAME,
    GENERIC_OPERATOR,
    GENERIC_ASSIGNMENT
} GenericKind;

/* ========== Operator Enum (FOP_* avoids y.tab.h OP_* token clash) ========== */

typedef enum {
    FOP_ADD, FOP_SUB, FOP_MUL, FOP_DIV, FOP_POWER, FOP_NEG, FOP_POS,
    FOP_EQ, FOP_NE, FOP_LT, FOP_LE, FOP_GT, FOP_GE,
    FOP_AND, FOP_OR, FOP_NOT, FOP_EQV, FOP_NEQV,
    FOP_CONCAT,
    FOP_DEFINED
} Operator;

/* ========== AST Node Kind Enum ========== */

typedef enum {
    /* Literals */
    AST_INT, AST_REAL, AST_COMPLEX, AST_LOGICAL, AST_STRING, AST_BOZ,

    /* Names and Designators */
    AST_NAME, AST_DESIGNATOR, AST_MEMBER_ACCESS, AST_SUBSTRING,

    /* Expressions */
    AST_BINOP, AST_UNARYOP, AST_PAREN_EXPR, AST_ARRAY_CONSTRUCTOR,
    AST_IMPLIED_DO, AST_ACTUAL_ARG, AST_SECTION_SUBSCRIPT,

    /* Type Specifiers */
    AST_INTRINSIC_TYPE, AST_DERIVED_TYPE_SPEC,
    AST_KIND_SELECTOR, AST_CHAR_SELECTOR,

    /* Declarations */
    AST_TYPE_DECL, AST_ATTR_SPEC, AST_ENTITY_DECL, AST_ARRAY_SPEC,
    AST_DATA_SET,

    /* Derived Types */
    AST_DERIVED_TYPE_DEF, AST_COMPONENT_DEF,

    /* Interface */
    AST_INTERFACE_BLOCK, AST_GENERIC_SPEC, AST_PROCEDURE_STMT,

    /* Program Units */
    AST_PROGRAM, AST_MODULE, AST_SUBROUTINE, AST_FUNCTION,
    AST_BLOCK_DATA, AST_CONTAINS,

    /* Specification Statements */
    AST_USE_STMT, AST_RENAME, AST_IMPLICIT_STMT, AST_IMPLICIT_NONE,
    AST_PARAMETER_STMT, AST_FORMAT_STMT, AST_INCLUDE_STMT, AST_ENTRY_STMT,
    AST_COMMON_STMT, AST_COMMON_BLOCK, AST_EQUIVALENCE_STMT,
    AST_DATA_STMT, AST_SAVE_STMT, AST_EXTERNAL_STMT, AST_INTRINSIC_STMT,
    AST_NAMELIST_STMT, AST_ACCESS_STMT,

    /* Executable Statements */
    AST_ASSIGNMENT, AST_POINTER_ASSIGNMENT, AST_CALL_STMT,
    AST_RETURN_STMT, AST_STOP_STMT, AST_PAUSE_STMT,
    AST_CONTINUE_STMT, AST_CYCLE_STMT, AST_EXIT_STMT,

    /* Control Constructs */
    AST_IF_STMT, AST_IF_CONSTRUCT, AST_ELSE_IF_BLOCK, AST_ARITHMETIC_IF,
    AST_DO_CONSTRUCT, AST_DO_WHILE, AST_DO_CONTROL,
    AST_SELECT_CASE, AST_CASE_BLOCK, AST_CASE_SELECTOR,
    AST_WHERE_STMT, AST_WHERE_CONSTRUCT, AST_ELSEWHERE_BLOCK,

    /* GOTO */
    AST_GOTO_STMT, AST_COMPUTED_GOTO, AST_ASSIGNED_GOTO,

    /* I/O Statements */
    AST_READ_STMT, AST_WRITE_STMT, AST_PRINT_STMT,
    AST_OPEN_STMT, AST_CLOSE_STMT, AST_INQUIRE_STMT,
    AST_BACKSPACE_STMT, AST_REWIND_STMT, AST_ENDFILE_STMT,
    AST_IO_CONTROL, AST_IO_IMPLIED_DO,

    /* Allocation */
    AST_ALLOCATE_STMT, AST_DEALLOCATE_STMT, AST_NULLIFY_STMT,

    /* Misc & Top-Level */
    AST_LABELED_STMT, AST_STMT_LIST, AST_SPEC_PART, AST_EXEC_PART,
    AST_TRANSLATION_UNIT
} AstKind;

/* ========== Dynamic List ========== */

struct AstList {
    AstNode **items;
    int count;
    int capacity;
};

/* ========== AST Node Structure ========== */

struct AstNode {
    AstKind kind;
    int lineno;
    union {
        long long int_val;
        double real_val;
        struct { double re; double im; } complex_val;
        int logical_val;
        char *str_val;
        struct { char base; char *digits; } boz;

        struct { char *id; } name;
        struct { AstNode *base; AstList *subscripts; } designator;
        struct { AstNode *object; char *component; } member;
        struct { AstNode *base; AstNode *start; AstNode *end; } substring;

        struct {
            Operator op;
            char *defined_op;
            AstNode *left;
            AstNode *right;
        } binop;
        struct {
            Operator op;
            char *defined_op;
            AstNode *operand;
        } unaryop;
        struct { AstNode *expr; } paren;
        struct { AstList *values; } array_ctor;
        struct {
            AstList *items;
            char *var;
            AstNode *start;
            AstNode *end;
            AstNode *stride;
        } implied_do;
        struct { char *keyword; AstNode *expr; } actual_arg;
        struct { AstNode *lower; AstNode *upper; AstNode *stride; } section;

        struct {
            IntrinsicTypeKind type_kind;
            AstNode *kind_selector;
            AstNode *char_selector;
        } intrinsic_type;
        struct { char *name; } derived_type_spec;
        struct { AstNode *kind_expr; } kind_selector;
        struct { AstNode *len_expr; AstNode *kind_expr; } char_selector;

        struct {
            AstNode *type_spec;
            AstList *attrs;
            AstList *entities;
        } type_decl;
        struct { AttributeKind attr; AstNode *detail; } attr_spec;
        struct {
            char *name;
            AstNode *array_spec;
            AstNode *char_len;
            AstNode *init;
        } entity_decl;
        struct { AstList *bounds; } array_spec;
        struct { AstList *objects; AstList *values; } data_set;

        struct { char *name; AstList *components; } derived_type_def;
        struct { AstNode *generic_spec; AstList *specs; } interface_block;
        struct { GenericKind gkind; char *name; } generic_spec;

        struct {
            char *name;
            AstNode *spec_part;
            AstNode *exec_part;
            AstList *contains;
        } program;
        struct {
            char *name;
            AstNode *spec_part;
            AstList *contains;
        } module;
        struct {
            char *name;
            AstList *args;
            AstNode *spec_part;
            AstNode *exec_part;
            AstList *contains;
            bool is_recursive;
        } subroutine;
        struct {
            char *name;
            AstList *args;
            AstNode *result_type;
            char *result_name;
            AstNode *spec_part;
            AstNode *exec_part;
            AstList *contains;
            bool is_recursive;
        } function;
        struct { char *name; AstNode *spec_part; } block_data;
        struct { AstList *subprograms; } contains;

        struct { char *module_name; bool is_only; AstList *items; } use_stmt;
        struct { char *local_name; char *use_name; } rename;
        struct { AstNode *type_spec; AstList *letter_specs; } implicit_stmt;
        struct { int label; char *spec; } format_stmt;
        struct { char *name; AstList *args; char *result; } entry_stmt;
        struct { char *name; AstList *objects; } common_block;
        struct { bool is_public; AstList *names; } access_stmt;

        struct { AstNode *lhs; AstNode *rhs; } assign;
        struct { char *name; AstList *args; } call_stmt;
        struct { AstNode *expr; } expr_stmt;
        struct { char *name; } name_stmt;

        struct { AstNode *cond; AstNode *stmt; } if_stmt;
        struct {
            char *name;
            AstNode *cond;
            AstNode *then_part;
            AstList *else_ifs;
            AstNode *else_part;
        } if_construct;
        struct { AstNode *cond; AstNode *body; } else_if_block;
        struct {
            AstNode *expr;
            int label_neg;
            int label_zero;
            int label_pos;
        } arith_if;
        struct { char *name; AstNode *control; AstNode *body; } do_construct;
        struct {
            char *var;
            AstNode *start;
            AstNode *end;
            AstNode *stride;
        } do_control;
        struct { char *name; AstNode *expr; AstList *cases; } select_case;
        struct { AstNode *selector; AstNode *body; } case_block;
        struct { bool is_default; AstList *values; } case_selector;
        struct {
            AstNode *mask;
            AstNode *body;
            AstList *masked_elsewheres;
            AstNode *elsewhere_body;
        } where_construct;

        struct { int label; } goto_stmt;
        struct { AstList *labels; AstNode *expr; } computed_goto;
        struct { char *var; AstList *labels; } assigned_goto;

        struct { AstList *controls; AstList *items; } io_stmt;
        struct { AstNode *format; AstList *items; } print_stmt;
        struct { char *keyword; AstNode *value; } io_control;
        struct { AstList *objects; AstNode *stat; } alloc_stmt;

        struct { int label; AstNode *stmt; } labeled;
        struct { AstList *stmts; } list;
    } data;
};

/* ========== List Functions ========== */

AstList *ast_list_new(void);
void ast_list_append(AstList *list, AstNode *node);
AstList *ast_list_single(AstNode *node);
void ast_list_free(AstList *list);

/* ========== Constructors ========== */

AstNode *ast_int(long long value);
AstNode *ast_real(double value);
AstNode *ast_complex(double re, double im);
AstNode *ast_logical(int value);
AstNode *ast_string(const char *value);
AstNode *ast_boz(char base, const char *digits);

AstNode *ast_name(const char *id);
AstNode *ast_designator(AstNode *base, AstList *subscripts);
AstNode *ast_member_access(AstNode *object, const char *component);
AstNode *ast_substring(AstNode *base, AstNode *start, AstNode *end);

AstNode *ast_binop(Operator op, AstNode *left, AstNode *right);
AstNode *ast_binop_defined(const char *op_str, AstNode *left, AstNode *right);
AstNode *ast_unaryop(Operator op, AstNode *operand);
AstNode *ast_unaryop_defined(const char *op_str, AstNode *operand);
AstNode *ast_paren_expr(AstNode *expr);
AstNode *ast_array_constructor(AstList *values);
AstNode *ast_implied_do(AstList *items, const char *var,
                        AstNode *start, AstNode *end, AstNode *stride);
AstNode *ast_actual_arg(const char *keyword, AstNode *expr);
AstNode *ast_section_subscript(AstNode *lower, AstNode *upper,
                               AstNode *stride);

AstNode *ast_intrinsic_type(IntrinsicTypeKind kind, AstNode *kind_sel,
                            AstNode *char_sel);
AstNode *ast_derived_type_spec(const char *name);
AstNode *ast_kind_selector(AstNode *kind_expr);
AstNode *ast_char_selector(AstNode *len_expr, AstNode *kind_expr);

AstNode *ast_type_decl(AstNode *type_spec, AstList *attrs, AstList *entities);
AstNode *ast_attr_spec(AttributeKind attr, AstNode *detail);
AstNode *ast_entity_decl(const char *name, AstNode *array_spec,
                         AstNode *char_len, AstNode *init);
AstNode *ast_array_spec(AstList *bounds);
AstNode *ast_data_set(AstList *objects, AstList *values);

AstNode *ast_derived_type_def(const char *name, AstList *components);
AstNode *ast_component_def(AstNode *type_spec, AstList *attrs,
                           AstList *entities);
AstNode *ast_interface_block(AstNode *generic_spec, AstList *specs);
AstNode *ast_generic_spec(GenericKind gkind, const char *name);
AstNode *ast_procedure_stmt(AstList *names);

AstNode *ast_program(const char *name, AstNode *spec_part,
                     AstNode *exec_part, AstList *contains);
AstNode *ast_module(const char *name, AstNode *spec_part, AstList *contains);
AstNode *ast_subroutine(const char *name, AstList *args, AstNode *spec_part,
                        AstNode *exec_part, AstList *contains,
                        bool is_recursive);
AstNode *ast_function(const char *name, AstList *args, AstNode *result_type,
                      const char *result_name, AstNode *spec_part,
                      AstNode *exec_part, AstList *contains,
                      bool is_recursive);
AstNode *ast_block_data(const char *name, AstNode *spec_part);
AstNode *ast_contains(AstList *subprograms);

AstNode *ast_use_stmt(const char *module_name, bool is_only, AstList *items);
AstNode *ast_rename(const char *local_name, const char *use_name);
AstNode *ast_implicit_stmt(AstNode *type_spec, AstList *letter_specs);
AstNode *ast_implicit_none(void);
AstNode *ast_parameter_stmt(AstList *defs);
AstNode *ast_format_stmt(int label, const char *spec);
AstNode *ast_include_stmt(const char *filename);
AstNode *ast_entry_stmt(const char *name, AstList *args, const char *result);
AstNode *ast_common_stmt(AstList *blocks);
AstNode *ast_common_block(const char *name, AstList *objects);
AstNode *ast_equivalence_stmt(AstList *sets);
AstNode *ast_data_stmt(AstList *sets);
AstNode *ast_save_stmt(AstList *entities);
AstNode *ast_external_stmt(AstList *names);
AstNode *ast_intrinsic_stmt(AstList *names);
AstNode *ast_namelist_stmt(AstList *groups);
AstNode *ast_access_stmt(bool is_public, AstList *names);

AstNode *ast_assignment(AstNode *lhs, AstNode *rhs);
AstNode *ast_pointer_assignment(AstNode *lhs, AstNode *rhs);
AstNode *ast_call_stmt(const char *name, AstList *args);
AstNode *ast_return_stmt(AstNode *alt_return);
AstNode *ast_stop_stmt(AstNode *code);
AstNode *ast_pause_stmt(AstNode *code);
AstNode *ast_continue_stmt(void);
AstNode *ast_cycle_stmt(const char *name);
AstNode *ast_exit_stmt(const char *name);

AstNode *ast_if_stmt(AstNode *cond, AstNode *stmt);
AstNode *ast_if_construct(const char *name, AstNode *cond,
                          AstNode *then_part, AstList *else_ifs,
                          AstNode *else_part);
AstNode *ast_else_if_block(AstNode *cond, AstNode *body);
AstNode *ast_arithmetic_if(AstNode *expr, int l1, int l2, int l3);
AstNode *ast_do_construct(const char *name, AstNode *control, AstNode *body);
AstNode *ast_do_while(AstNode *cond);
AstNode *ast_do_control(const char *var, AstNode *start,
                        AstNode *end, AstNode *stride);
AstNode *ast_select_case(const char *name, AstNode *expr, AstList *cases);
AstNode *ast_case_block(AstNode *selector, AstNode *body);
AstNode *ast_case_selector(bool is_default, AstList *values);
AstNode *ast_where_stmt(AstNode *mask, AstNode *stmt);
AstNode *ast_where_construct(AstNode *mask, AstNode *body,
                             AstList *masked_elsewheres,
                             AstNode *elsewhere_body);
AstNode *ast_elsewhere_block(AstNode *mask, AstNode *body);

AstNode *ast_goto_stmt(int label);
AstNode *ast_computed_goto(AstList *labels, AstNode *expr);
AstNode *ast_goto_assigned(const char *var, AstList *labels);

AstNode *ast_io_stmt(AstKind kind, AstList *controls, AstList *items);
AstNode *ast_print_stmt(AstNode *format, AstList *items);
AstNode *ast_io_control(const char *keyword, AstNode *value);
AstNode *ast_io_implied_do(AstList *items, const char *var,
                           AstNode *start, AstNode *end, AstNode *stride);

AstNode *ast_allocate_stmt(AstList *objects, AstNode *stat);
AstNode *ast_deallocate_stmt(AstList *objects, AstNode *stat);
AstNode *ast_nullify_stmt(AstList *objects);

AstNode *ast_labeled_stmt(int label, AstNode *stmt);
AstNode *ast_stmt_list(AstList *stmts);
AstNode *ast_spec_part(AstList *stmts);
AstNode *ast_exec_part(AstList *stmts);
AstNode *ast_translation_unit(AstList *units);

/* ========== Memory & Output ========== */

void ast_free(AstNode *node);
void ast_print(AstNode *node, int indent);
void ast_print_dot(AstNode *node, FILE *out);
const char *ast_kind_name(AstKind kind);
const char *op_name(Operator op);

#endif /* FORTRAN_AST_H */
