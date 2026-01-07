/*
 * ast.h - Fortran 90 AST Type Definitions
 *
 * Defines the AST node types using a tagged union pattern.
 */

#ifndef FORTRAN_AST_H
#define FORTRAN_AST_H

#include <stdlib.h>
#include <stdbool.h>

extern int yylineno;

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
    ATTR_RECURSIVE,
    ATTR_PURE,
    ATTR_ELEMENTAL
} AttributeKind;

/* ========== Generic Spec Kinds (for interfaces) ========== */
typedef enum {
    GENERIC_NAME,       /* INTERFACE name */
    GENERIC_OPERATOR,   /* INTERFACE OPERATOR(op) */
    GENERIC_ASSIGNMENT  /* INTERFACE ASSIGNMENT(=) */
} GenericKind;

/* ========== Operator Enum ========== */
typedef enum {
    /* Arithmetic */
    OP_ADD,
    OP_SUB,
    OP_MUL,
    OP_DIV,
    OP_POWER,
    OP_NEG,
    OP_POS,

    /* Relational */
    OP_EQ,
    OP_NE,
    OP_LT,
    OP_LE,
    OP_GT,
    OP_GE,

    /* Logical */
    OP_AND,
    OP_OR,
    OP_NOT,
    OP_EQV,
    OP_NEQV,

    /* String */
    OP_CONCAT,

    /* User-defined */
    OP_DEFINED
} Operator;

/* ========== AST Node Kind Enum ========== */
typedef enum {
    /* Literals */
    AST_INT,
    AST_REAL,
    AST_COMPLEX,
    AST_LOGICAL,
    AST_STRING,
    AST_BOZ,

    /* Names and Designators */
    AST_NAME,
    AST_DESIGNATOR,
    AST_MEMBER_ACCESS,
    AST_SUBSTRING,

    /* Expressions */
    AST_BINOP,
    AST_UNARYOP,
    AST_PAREN_EXPR,
    AST_ARRAY_CONSTRUCTOR,
    AST_IMPLIED_DO,
    AST_ACTUAL_ARG,
    AST_SECTION_SUBSCRIPT,

    /* Type Specifiers */
    AST_INTRINSIC_TYPE,
    AST_DERIVED_TYPE_SPEC,
    AST_KIND_SELECTOR,
    AST_CHAR_SELECTOR,

    /* Declarations */
    AST_TYPE_DECL,
    AST_ATTR_SPEC,
    AST_ENTITY_DECL,
    AST_ARRAY_SPEC,
    AST_DIMENSION_BOUND,

    /* Derived Types */
    AST_DERIVED_TYPE_DEF,
    AST_COMPONENT_DEF,

    /* Interface */
    AST_INTERFACE_BLOCK,
    AST_GENERIC_SPEC,
    AST_PROCEDURE_STMT,

    /* Program Units */
    AST_PROGRAM,
    AST_MODULE,
    AST_SUBROUTINE,
    AST_FUNCTION,
    AST_BLOCK_DATA,
    AST_CONTAINS,

    /* Specification Statements */
    AST_USE_STMT,
    AST_RENAME,
    AST_IMPLICIT_STMT,
    AST_IMPLICIT_NONE,
    AST_PARAMETER_STMT,
    AST_FORMAT_STMT,
    AST_INCLUDE_STMT,
    AST_ENTRY_STMT,
    AST_COMMON_STMT,
    AST_COMMON_BLOCK,
    AST_EQUIVALENCE_STMT,
    AST_DATA_STMT,
    AST_SAVE_STMT,
    AST_EXTERNAL_STMT,
    AST_INTRINSIC_STMT,
    AST_NAMELIST_STMT,

    /* Executable Statements */
    AST_ASSIGNMENT,
    AST_POINTER_ASSIGNMENT,
    AST_CALL_STMT,
    AST_RETURN_STMT,
    AST_STOP_STMT,
    AST_PAUSE_STMT,
    AST_CONTINUE_STMT,
    AST_CYCLE_STMT,
    AST_EXIT_STMT,

    /* Control Constructs */
    AST_IF_STMT,
    AST_IF_CONSTRUCT,
    AST_ELSE_IF_BLOCK,
    AST_ELSE_BLOCK,
    AST_DO_CONSTRUCT,
    AST_DO_WHILE,
    AST_DO_CONTROL,
    AST_SELECT_CASE,
    AST_CASE_BLOCK,
    AST_CASE_SELECTOR,
    AST_WHERE_STMT,
    AST_WHERE_CONSTRUCT,
    AST_ELSEWHERE_BLOCK,
    AST_FORALL_STMT,
    AST_FORALL_CONSTRUCT,
    AST_FORALL_TRIPLET,

    /* GOTO */
    AST_GOTO_STMT,
    AST_COMPUTED_GOTO,
    AST_ASSIGNED_GOTO,

    /* I/O Statements */
    AST_READ_STMT,
    AST_WRITE_STMT,
    AST_PRINT_STMT,
    AST_OPEN_STMT,
    AST_CLOSE_STMT,
    AST_INQUIRE_STMT,
    AST_BACKSPACE_STMT,
    AST_REWIND_STMT,
    AST_ENDFILE_STMT,
    AST_IO_CONTROL,
    AST_IO_IMPLIED_DO,

    /* Allocation */
    AST_ALLOCATE_STMT,
    AST_DEALLOCATE_STMT,
    AST_NULLIFY_STMT,

    /* Misc */
    AST_LABELED_STMT,
    AST_STMT_LIST,
    AST_SPEC_PART,
    AST_EXEC_PART,
    AST_END_STMT,

    /* Top Level */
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
        /* Literals */
        long long int_val;
        double real_val;
        struct { double re; double im; } complex_val;
        int logical_val;
        char *str_val;
        struct { char base; char *digits; } boz;

        /* Name */
        struct { char *id; } name;

        /* Designator */
        struct {
            AstNode *base;
            AstList *subscripts;
        } designator;

        /* Member access */
        struct {
            AstNode *object;
            char *component;
        } member;

        /* Substring */
        struct {
            AstNode *parent;
            AstNode *start;
            AstNode *end;
        } substring;

        /* Binary/Unary ops */
        struct { Operator op; AstNode *left; AstNode *right; } binop;
        struct { Operator op; AstNode *operand; } unaryop;

        /* Array constructor */
        struct { AstList *elements; } array_ctor;

        /* Implied DO */
        struct {
            AstList *exprs;
            char *var;
            AstNode *start;
            AstNode *end;
            AstNode *stride;
        } implied_do;

        /* Section subscript (triplet) */
        struct {
            AstNode *lower;
            AstNode *upper;
            AstNode *stride;
        } section;

        /* Actual argument */
        struct {
            char *keyword;
            AstNode *expr;
        } actual_arg;

        /* Type specifier */
        struct {
            int type_kind;  /* IntrinsicTypeKind */
            AstNode *kind_sel;
            AstNode *char_len;
        } intrinsic_type;

        /* Derived type spec */
        struct { char *type_name; } derived_type;

        /* Kind/Char selector */
        struct { AstNode *expr; } kind_selector;
        struct { AstNode *len; AstNode *kind; } char_selector;

        /* Type declaration */
        struct {
            AstNode *type_spec;
            AstList *attrs;
            AstList *entities;
        } type_decl;

        /* Attribute spec */
        struct {
            int attr_kind;
            AstNode *value;
        } attr_spec;

        /* Generic spec (for interfaces) */
        struct {
            int kind;           /* GenericKind */
            char *operator_name;  /* For OPERATOR, the op symbol */
        } generic_spec;

        /* Entity declaration */
        struct {
            char *name;
            AstNode *array_spec;
            AstNode *char_len;
            AstNode *init;
        } entity_decl;

        /* Array spec */
        struct { AstList *bounds; } array_spec;

        /* Dimension bound */
        struct { AstNode *lower; AstNode *upper; } dim_bound;

        /* Program */
        struct {
            char *name;
            AstNode *spec_part;
            AstNode *exec_part;
            AstList *internal;
        } program;

        /* Module */
        struct {
            char *name;
            AstNode *spec_part;
            AstList *subprograms;
        } module;

        /* Subroutine */
        struct {
            char *name;
            AstList *args;
            AstNode *spec_part;
            AstNode *exec_part;
            AstList *internal;
        } subroutine;

        /* Function */
        struct {
            char *name;
            AstList *args;
            char *result_name;
            AstNode *type_spec;
            AstNode *spec_part;
            AstNode *exec_part;
            AstList *internal;
        } function;

        /* Block data */
        struct {
            char *name;
            AstNode *spec_part;
        } block_data;

        /* USE statement */
        struct {
            char *module_name;
            bool only;
            AstList *renames;
        } use_stmt;

        /* Rename */
        struct {
            char *local_name;
            char *use_name;
        } rename;

        /* Implicit */
        struct {
            AstNode *type_spec;
            AstList *letter_specs;
        } implicit_stmt;

        /* Assignment */
        struct { AstNode *lhs; AstNode *rhs; } assignment;

        /* Pointer assignment */
        struct { AstNode *pointer; AstNode *target; } ptr_assign;

        /* CALL */
        struct {
            char *name;
            AstList *args;
        } call_stmt;

        /* IF statement */
        struct {
            AstNode *condition;
            AstNode *then_stmt;
        } if_stmt;

        /* IF construct */
        struct {
            char *construct_name;
            AstNode *condition;
            AstNode *then_block;
            AstList *else_if_blocks;
            AstNode *else_block;
        } if_construct;

        /* ELSE IF block */
        struct {
            AstNode *condition;
            AstNode *block;
        } else_if_block;

        /* ELSE block */
        struct { AstNode *block; } else_block;

        /* DO construct */
        struct {
            char *construct_name;
            AstNode *control;
            AstNode *block;
            int terminal_label;
        } do_construct;

        /* DO control */
        struct {
            char *var;
            AstNode *start;
            AstNode *end;
            AstNode *stride;
        } do_control;

        /* DO WHILE */
        struct {
            char *construct_name;
            AstNode *condition;
            AstNode *block;
        } do_while;

        /* SELECT CASE */
        struct {
            char *construct_name;
            AstNode *selector;
            AstList *cases;
        } select_case;

        /* CASE block */
        struct {
            AstNode *selector;
            AstNode *block;
        } case_block;

        /* CASE selector */
        struct {
            bool is_default;
            AstList *ranges;
        } case_selector;

        /* GOTO */
        struct { int label; } goto_stmt;
        struct { AstList *labels; AstNode *expr; } computed_goto;
        struct { char *var; AstList *labels; } assigned_goto;

        /* I/O */
        struct {
            AstList *controls;
            AstList *items;
        } io_stmt;

        struct {
            char *keyword;
            AstNode *value;
        } io_control;

        /* RETURN */
        struct { AstNode *expr; } return_stmt;

        /* STOP/PAUSE */
        struct { AstNode *code; } stop_stmt;

        /* CYCLE/EXIT */
        struct { char *construct_name; } cycle_exit;

        /* Labeled statement */
        struct {
            int label;
            AstNode *stmt;
        } labeled_stmt;

        /* FORMAT statement */
        struct {
            int label;
            char *format_spec;
        } format_stmt;

        /* Include statement */
        struct {
            char *filename;
        } include_stmt;

        /* Statement/spec/exec lists */
        struct { AstList *stmts; } stmt_list;

        /* END statement */
        struct {
            int end_kind;
            char *name;
        } end_stmt;

        /* Translation unit */
        struct { AstList *units; } trans_unit;

        /* CONTAINS */
        struct { AstList *subprograms; } contains;

    } data;
};

/* ========== List Functions ========== */
AstList *ast_list_new(void);
void ast_list_append(AstList *list, AstNode *node);
void ast_list_append_list(AstList *list, AstList *other);
AstList *ast_list_single(AstNode *node);

/* ========== Constructor Functions ========== */
/* Literals */
AstNode *ast_int(long long value);
AstNode *ast_real(double value);
AstNode *ast_complex(double re, double im);
AstNode *ast_logical(int value);
AstNode *ast_string(const char *value);
AstNode *ast_boz(char base, const char *digits);

/* Names/Designators */
AstNode *ast_name(const char *id);
AstNode *ast_designator(AstNode *base, AstList *subscripts);
AstNode *ast_member_access(AstNode *object, const char *component);
AstNode *ast_substring(AstNode *parent, AstNode *start, AstNode *end);

/* Expressions */
AstNode *ast_binop(Operator op, AstNode *left, AstNode *right);
AstNode *ast_unaryop(Operator op, AstNode *operand);
AstNode *ast_paren_expr(AstNode *expr);
AstNode *ast_array_constructor(AstList *elements);
AstNode *ast_implied_do(AstList *exprs, const char *var,
                        AstNode *start, AstNode *end, AstNode *stride);
AstNode *ast_section_subscript(AstNode *lower, AstNode *upper, AstNode *stride);
AstNode *ast_actual_arg(const char *keyword, AstNode *expr);

/* Program Units */
AstNode *ast_program(const char *name, AstNode *spec, AstNode *exec, AstList *internal);
AstNode *ast_module(const char *name, AstNode *spec, AstList *subprograms);
AstNode *ast_subroutine(const char *name, AstList *args, AstNode *spec,
                        AstNode *exec, AstList *internal);
AstNode *ast_function(const char *name, AstList *args, const char *result,
                      AstNode *type, AstNode *spec, AstNode *exec, AstList *internal);
AstNode *ast_block_data(const char *name, AstNode *spec);
AstNode *ast_contains(AstList *subprograms);
AstNode *ast_end_stmt(int end_kind, const char *name);

/* Specification */
AstNode *ast_spec_part(AstList *stmts);
AstNode *ast_exec_part(AstList *stmts);
AstNode *ast_stmt_list(AstList *stmts);
AstNode *ast_implicit_none(void);
AstNode *ast_parameter_stmt(AstList *params);

/* Type Declarations */
AstNode *ast_intrinsic_type(IntrinsicTypeKind kind, AstNode *kind_sel, AstNode *char_sel);
AstNode *ast_kind_selector(AstNode *expr);
AstNode *ast_char_selector(AstNode *len, AstNode *kind);
AstNode *ast_type_decl(AstNode *type_spec, AstList *attrs, AstList *entities);
AstNode *ast_attr_spec(AttributeKind kind, AstNode *value);
AstNode *ast_entity_decl(const char *name, AstNode *array_spec, AstNode *char_len, AstNode *init);
AstNode *ast_array_spec(AstList *bounds);

/* Executable Statements */
AstNode *ast_assignment(AstNode *lhs, AstNode *rhs);
AstNode *ast_if_stmt(AstNode *cond, AstNode *then_stmt);
AstNode *ast_if_construct(const char *name, AstNode *cond, AstNode *then_block,
                          AstList *else_if_blocks, AstNode *else_block);
AstNode *ast_else_if_block(AstNode *cond, AstNode *block);
AstNode *ast_do_construct(const char *name, AstNode *control, AstNode *block);
AstNode *ast_do_control(const char *var, AstNode *start, AstNode *end, AstNode *stride);
AstNode *ast_do_while(AstNode *cond);
AstNode *ast_print_stmt(AstNode *format, AstList *items);
AstNode *ast_call_stmt(const char *name, AstList *args);
AstNode *ast_continue_stmt(void);
AstNode *ast_cycle_stmt(const char *name);
AstNode *ast_exit_stmt(const char *name);
AstNode *ast_return_stmt(AstNode *expr);
AstNode *ast_stop_stmt(AstNode *code);

/* USE statement */
AstNode *ast_use_stmt(const char *module_name, bool only, AstList *renames);
AstNode *ast_rename(const char *local_name, const char *use_name);

/* INTERFACE block */
AstNode *ast_interface_block(AstNode *generic_spec, AstList *specs);
AstNode *ast_generic_spec(GenericKind kind, const char *operator_name);
AstNode *ast_procedure_stmt(AstList *names);

/* I/O Statements */
AstNode *ast_io_stmt(AstKind kind, AstList *controls, AstList *items);
AstNode *ast_io_control(const char *keyword, AstNode *value);
AstNode *ast_io_implied_do(AstList *items, const char *var,
                           AstNode *start, AstNode *end, AstNode *stride);

/* SELECT CASE */
AstNode *ast_select_case(const char *name, AstNode *selector, AstList *cases);
AstNode *ast_case_block(AstNode *selector, AstNode *block);
AstNode *ast_case_selector(bool is_default, AstList *ranges);

/* WHERE */
AstNode *ast_where_construct(AstNode *cond, AstNode *body, AstList *elsewhere, AstNode *default_else);
AstNode *ast_where_stmt(AstNode *cond, AstNode *stmt);
AstNode *ast_elsewhere_block(AstNode *cond, AstNode *block);

/* FORALL */
AstNode *ast_forall_construct(AstList *triplets, AstNode *mask, AstNode *body);
AstNode *ast_forall_stmt(AstList *triplets, AstNode *mask, AstNode *stmt);
AstNode *ast_forall_triplet(const char *var, AstNode *start, AstNode *end, AstNode *stride);

/* GOTO */
AstNode *ast_goto_stmt(int label);
AstNode *ast_computed_goto(AstList *labels, AstNode *expr);
AstNode *ast_goto_assigned(const char *var, AstList *labels);
AstNode *ast_arithmetic_if(AstNode *expr, int label1, int label2, int label3);
AstNode *ast_pause_stmt(AstNode *code);

/* Labeled Statement */
AstNode *ast_labeled_stmt(int label, AstNode *stmt);

/* Specification Statements */
AstNode *ast_data_stmt(AstList *sets);
AstNode *ast_common_stmt(AstList *blocks);
AstNode *ast_common_block(const char *name, AstList *objects);
AstNode *ast_equivalence_stmt(AstList *sets);
AstNode *ast_namelist_stmt(AstList *groups);
AstNode *ast_save_stmt(AstList *names);
AstNode *ast_external_stmt(AstList *names);
AstNode *ast_intrinsic_stmt(AstList *names);
AstNode *ast_implicit_stmt(AstNode *type_spec, AstList *letter_specs);
AstNode *ast_format_stmt(int label, const char *format_str);
AstNode *ast_include_stmt(const char *filename);

/* Derived Types */
AstNode *ast_derived_type_def(const char *name, AstList *components);
AstNode *ast_derived_type_spec(const char *type_name);
AstNode *ast_component_def(AstNode *type_spec, AstList *attrs, AstList *decls);

/* Allocation */
AstNode *ast_allocate_stmt(AstList *allocs, AstNode *stat);
AstNode *ast_deallocate_stmt(AstList *names, AstNode *stat);
AstNode *ast_nullify_stmt(AstList *names);
AstNode *ast_pointer_assignment(AstNode *pointer, AstNode *target);

/* ENTRY */
AstNode *ast_entry_stmt(const char *name, AstList *args, const char *result);

/* Access Statements */
AstNode *ast_access_stmt(bool is_public, AstList *names);

/* Top Level */
AstNode *ast_translation_unit(AstList *units);

/* Debug */
void ast_print(AstNode *node, int indent);
const char *ast_kind_name(AstKind kind);
const char *op_name(Operator op);

#endif /* FORTRAN_AST_H */
