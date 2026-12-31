/*
 * ast.h - C99 Abstract Syntax Tree definitions
 *
 * Tagged-union AST for ISO/IEC 9899:1999 (C99) syntax.
 * Line numbers are captured automatically from lex_lineno.
 */

#ifndef C99_AST_H
#define C99_AST_H

#include <stdbool.h>
#include <stdio.h>
#include <stdlib.h>

extern int lex_lineno;
extern int lex_col;
extern const char *lex_filename;

typedef struct AstNode AstNode;
typedef struct AstList AstList;

/* ========== Operator Types ========== */

typedef enum {
    /* Binary arithmetic */
    OP_ADD, OP_SUB, OP_MUL, OP_DIV, OP_MOD,
    /* Binary bitwise */
    OP_LSHIFT, OP_RSHIFT, OP_BITOR, OP_BITXOR, OP_BITAND,
    /* Binary logical */
    OP_AND, OP_OR,
    /* Comparison */
    OP_EQ, OP_NE, OP_LT, OP_LE, OP_GT, OP_GE,
    /* Unary */
    OP_NOT, OP_BITNOT, OP_NEG, OP_POS, OP_DEREF, OP_ADDROF,
    OP_PREINC, OP_PREDEC, OP_POSTINC, OP_POSTDEC,
    /* Assignment */
    OP_ASSIGN, OP_ADD_ASSIGN, OP_SUB_ASSIGN, OP_MUL_ASSIGN,
    OP_DIV_ASSIGN, OP_MOD_ASSIGN, OP_LSHIFT_ASSIGN, OP_RSHIFT_ASSIGN,
    OP_AND_ASSIGN, OP_XOR_ASSIGN, OP_OR_ASSIGN
} Operator;

/* ========== AST Node Kind ========== */

typedef enum {
    /* Literals */
    AST_INT, AST_FLOAT, AST_CHAR, AST_STRING,
    /* Expressions */
    AST_NAME, AST_BINOP, AST_UNARYOP, AST_ASSIGN, AST_CALL,
    AST_SUBSCRIPT, AST_MEMBER, AST_PTRMEMBER, AST_TERNARY, AST_COMMA,
    AST_CAST, AST_COMPOUND_LITERAL, AST_SIZEOF_EXPR, AST_SIZEOF_TYPE,
    /* Declarations */
    AST_DECL, AST_INIT_DECLARATOR, AST_POINTER, AST_ARRAY_DECL,
    AST_FUNC_DECL, AST_PARAM, AST_ELLIPSIS_PARAM,
    /* Type specifiers */
    AST_TYPE_SPEC, AST_STRUCT_SPEC, AST_UNION_SPEC, AST_ENUM_SPEC,
    AST_ENUMERATOR, AST_TYPEDEF_NAME, AST_TYPE_NAME,
    /* Struct/Union members */
    AST_STRUCT_DECL, AST_FIELD_DECL,
    /* Initializers */
    AST_INIT_LIST, AST_DESIGNATION, AST_DESIGNATOR,
    /* Statements */
    AST_COMPOUND, AST_EXPR_STMT, AST_IF, AST_SWITCH,
    AST_CASE, AST_DEFAULT, AST_WHILE, AST_DO_WHILE, AST_FOR,
    AST_GOTO, AST_CONTINUE, AST_BREAK, AST_RETURN, AST_LABELED,
    AST_EMPTY_STMT,
    /* Top-level */
    AST_TRANSLATION_UNIT, AST_FUNC_DEF,
    /* Storage class and qualifiers */
    AST_STORAGE_CLASS, AST_TYPE_QUAL, AST_FUNC_SPEC
} AstKind;

/* Storage class specifiers (C99 6.7.1) */
typedef enum {
    SC_NONE, SC_TYPEDEF, SC_EXTERN, SC_STATIC, SC_AUTO, SC_REGISTER
} StorageClass;

/* Type qualifiers bitmask (C99 6.7.3) */
typedef enum {
    TQ_NONE = 0, TQ_CONST = 1, TQ_VOLATILE = 2, TQ_RESTRICT = 4
} TypeQual;

/* Type specifier kinds (C99 6.7.2) */
typedef enum {
    TS_VOID, TS_CHAR, TS_SHORT, TS_INT, TS_LONG, TS_FLOAT, TS_DOUBLE,
    TS_SIGNED, TS_UNSIGNED, TS_BOOL, TS_COMPLEX, TS_IMAGINARY,
    TS_STRUCT, TS_UNION, TS_ENUM, TS_TYPEDEF_NAME
} TypeSpecKind;

/* ========== AST List ========== */

struct AstList {
    AstNode **items;
    int count;
    int capacity;
};

/* ========== AST Node ========== */

struct AstNode {
    AstKind kind;
    int lineno;
    union {
        /* Literals */
        unsigned long long int_val;
        double float_val;
        int char_val;
        char *str_val;

        /* Identifier */
        struct { char *id; } name;

        /* Binary op */
        struct { Operator op; AstNode *left; AstNode *right; } binop;

        /* Unary op */
        struct { Operator op; AstNode *operand; } unaryop;

        /* Assignment */
        struct { Operator op; AstNode *left; AstNode *right; } assign;

        /* Call */
        struct { AstNode *func; AstList *args; } call;

        /* Subscript */
        struct { AstNode *array; AstNode *index; } subscript;

        /* Member access (. and ->) */
        struct { AstNode *obj; char *member; } member;

        /* Ternary conditional */
        struct {
            AstNode *cond;
            AstNode *then_expr;
            AstNode *else_expr;
        } ternary;

        /* Comma expression */
        struct { AstNode *left; AstNode *right; } comma;

        /* Cast and compound literal */
        struct { AstNode *type_name; AstNode *expr; } cast;

        /* Sizeof */
        struct { AstNode *operand; } sizeof_op;

        /* Declaration */
        struct { AstList *specs; AstList *declarators; } decl;

        /* Init declarator */
        struct { AstNode *declarator; AstNode *initializer; } init_decl;

        /* Pointer declarator */
        struct { int qualifiers; AstNode *pointee; } pointer;

        /* Array declarator */
        struct {
            AstNode *declarator;
            AstNode *size;
            bool has_static;
            int qualifiers;
            bool is_vla_star;
        } array_decl;

        /* Function declarator */
        struct {
            AstNode *declarator;
            AstList *params;
            bool is_variadic;
        } func_decl;

        /* Parameter */
        struct { AstList *specs; AstNode *declarator; } param;

        /* Type specifier */
        struct { TypeSpecKind kind; char *name; AstNode *spec; } type_spec;

        /* Struct/Union specifier */
        struct { char *tag; AstList *members; } struct_spec;

        /* Enum specifier */
        struct { char *tag; AstList *enumerators; } enum_spec;

        /* Enumerator */
        struct { char *name; AstNode *value; } enumerator;

        /* Type name (for casts, sizeof, compound literals) */
        struct { AstList *specs; AstNode *abstract_decl; } type_name;

        /* Struct member declaration */
        struct { AstList *specs; AstList *declarators; } struct_decl;

        /* Field declarator */
        struct { AstNode *declarator; AstNode *bitfield; } field_decl;

        /* Initializer list */
        struct { AstList *items; } init_list;

        /* Designation */
        struct { AstList *designators; AstNode *initializer; } designation;

        /* Designator */
        struct { bool is_field; char *field; AstNode *index; } designator;

        /* Compound statement */
        struct { AstList *items; } compound;

        /* Expression statement */
        struct { AstNode *expr; } expr_stmt;

        /* If statement */
        struct {
            AstNode *cond;
            AstNode *then_stmt;
            AstNode *else_stmt;
        } if_stmt;

        /* Switch statement */
        struct { AstNode *expr; AstNode *body; } switch_stmt;

        /* Case label */
        struct { AstNode *expr; AstNode *stmt; } case_stmt;

        /* Default label */
        struct { AstNode *stmt; } default_stmt;

        /* While / Do-while */
        struct { AstNode *cond; AstNode *body; } while_stmt;

        /* For statement */
        struct {
            AstNode *init;
            AstNode *cond;
            AstNode *incr;
            AstNode *body;
        } for_stmt;

        /* Goto */
        struct { char *label; } goto_stmt;

        /* Return */
        struct { AstNode *value; } return_stmt;

        /* Labeled statement */
        struct { char *label; AstNode *stmt; } labeled_stmt;

        /* Translation unit */
        struct { AstList *decls; } trans_unit;

        /* Function definition (optional kr_decls for K&R C99 6.9.1) */
        struct {
            AstList *specs;
            AstNode *declarator;
            AstList *kr_decls;
            AstNode *body;
        } func_def;

        /* Storage class */
        struct { StorageClass sc; } storage_class;

        /* Type qualifier */
        struct { int quals; } type_qual;
    } data;
};

/* ========== List Functions ========== */

AstList *ast_list_new(void);
void ast_list_append(AstList *list, AstNode *node);
void ast_list_append_list(AstList *list, AstList *other);
AstList *ast_list_single(AstNode *node);
void ast_list_free(AstList *list);

/* ========== Literal Constructors ========== */

AstNode *ast_int(unsigned long long value);
AstNode *ast_float(double value);
AstNode *ast_char(int value);
AstNode *ast_string(const char *value);

/* ========== Expression Constructors ========== */

AstNode *ast_name(const char *id);
AstNode *ast_binop(Operator op, AstNode *left, AstNode *right);
AstNode *ast_unaryop(Operator op, AstNode *operand);
AstNode *ast_assign_expr(Operator op, AstNode *left, AstNode *right);
AstNode *ast_call(AstNode *func, AstList *args);
AstNode *ast_subscript(AstNode *array, AstNode *index);
AstNode *ast_member(AstNode *obj, const char *member);
AstNode *ast_ptrmember(AstNode *obj, const char *member);
AstNode *ast_ternary(AstNode *cond, AstNode *then_expr, AstNode *else_expr);
AstNode *ast_comma(AstNode *left, AstNode *right);
AstNode *ast_cast(AstNode *type_name, AstNode *expr);
AstNode *ast_compound_literal(AstNode *type_name, AstNode *init_list);
AstNode *ast_sizeof_expr(AstNode *expr);
AstNode *ast_sizeof_type(AstNode *type_name);

/* ========== Declaration Constructors ========== */

AstNode *ast_decl(AstList *specs, AstList *declarators);
AstNode *ast_init_declarator(AstNode *declarator, AstNode *initializer);
AstNode *ast_pointer(int qualifiers, AstNode *pointee);
AstNode *ast_array_decl(AstNode *declarator, AstNode *size,
                        bool has_static, int qualifiers, bool is_vla_star);
AstNode *ast_func_declarator(AstNode *declarator, AstList *params,
                             bool is_variadic);
AstNode *ast_param(AstList *specs, AstNode *declarator);
AstNode *ast_ellipsis_param(void);

/* ========== Type Constructors ========== */

AstNode *ast_type_spec(TypeSpecKind kind, const char *name, AstNode *spec);
AstNode *ast_struct_spec(const char *tag, AstList *members);
AstNode *ast_union_spec(const char *tag, AstList *members);
AstNode *ast_enum_spec(const char *tag, AstList *enumerators);
AstNode *ast_enumerator(const char *name, AstNode *value);
AstNode *ast_type_name(AstList *specs, AstNode *abstract_decl);
AstNode *ast_struct_decl(AstList *specs, AstList *declarators);
AstNode *ast_field_decl(AstNode *declarator, AstNode *bitfield);

/* ========== Initializer Constructors ========== */

AstNode *ast_init_list(AstList *items);
AstNode *ast_designation(AstList *designators, AstNode *initializer);
AstNode *ast_designator_field(const char *field);
AstNode *ast_designator_index(AstNode *index);

/* ========== Statement Constructors ========== */

AstNode *ast_compound(AstList *items);
AstNode *ast_expr_stmt(AstNode *expr);
AstNode *ast_empty_stmt(void);
AstNode *ast_if_stmt(AstNode *cond, AstNode *then_stmt, AstNode *else_stmt);
AstNode *ast_switch_stmt(AstNode *expr, AstNode *body);
AstNode *ast_case_stmt(AstNode *expr, AstNode *stmt);
AstNode *ast_default_stmt(AstNode *stmt);
AstNode *ast_while_stmt(AstNode *cond, AstNode *body);
AstNode *ast_do_while_stmt(AstNode *body, AstNode *cond);
AstNode *ast_for_stmt(AstNode *init, AstNode *cond,
                      AstNode *incr, AstNode *body);
AstNode *ast_goto_stmt(const char *label);
AstNode *ast_continue_stmt(void);
AstNode *ast_break_stmt(void);
AstNode *ast_return_stmt(AstNode *value);
AstNode *ast_labeled_stmt(const char *label, AstNode *stmt);

/* ========== Top-level Constructors ========== */

AstNode *ast_translation_unit(AstList *decls);
AstNode *ast_func_def(AstList *specs, AstNode *declarator,
                      AstList *kr_decls, AstNode *body);

/* ========== Specifier Constructors ========== */

AstNode *ast_storage_class(StorageClass sc);
AstNode *ast_type_qual(int quals);
AstNode *ast_func_spec(void);

/* ========== Typedef Symbol Table (C99 6.7.7 Lexer Feedback) ========== */

void symtab_push_scope(void);
void symtab_pop_scope(void);
void symtab_add(const char *name, bool is_typedef);
bool symtab_is_typedef(const char *name);
void symtab_clear(void);
const char *ast_declarator_name(const AstNode *decl);
bool ast_specs_has_typedef(const AstList *specs);

/* ========== Memory Management & Output ========== */

void ast_free(AstNode *node);
void ast_print(AstNode *node, int indent);
void ast_print_dot(AstNode *node, FILE *out);
const char *ast_kind_name(AstKind kind);
const char *op_name(Operator op);

#endif /* C99_AST_H */
