/*
 * ast.h - AST node definitions for JavaScript ES5.1 parser
 */

#ifndef AST_H
#define AST_H

#include <stddef.h>

/* Forward declarations */
struct AstNode;
struct AstList;

typedef struct AstNode AstNode;
typedef struct AstList AstList;

/* Operator enumeration */
typedef enum {
    /* Arithmetic */
    OP_ADD, OP_SUB, OP_MUL, OP_DIV, OP_MOD,
    /* Bitwise */
    OP_BITOR, OP_BITXOR, OP_BITAND, OP_SHL, OP_SHR, OP_USHR,
    /* Logical */
    OP_OR, OP_AND, OP_NOT,
    /* Comparison */
    OP_EQ, OP_NE, OP_STRICTEQ, OP_STRICTNE, OP_LT, OP_LE, OP_GT, OP_GE,
    /* Special binary */
    OP_IN, OP_INSTANCEOF,
    /* Unary keyword */
    OP_TYPEOF, OP_VOID, OP_DELETE,
    /* Unary arithmetic */
    OP_NEG, OP_POS, OP_BITNOT,
    /* Increment/Decrement */
    OP_PREINC, OP_PREDEC, OP_POSTINC, OP_POSTDEC,
    /* Assignment */
    OP_ASSIGN,
    OP_ADD_ASSIGN, OP_SUB_ASSIGN, OP_MUL_ASSIGN, OP_DIV_ASSIGN, OP_MOD_ASSIGN,
    OP_SHL_ASSIGN, OP_SHR_ASSIGN, OP_USHR_ASSIGN,
    OP_AND_ASSIGN, OP_OR_ASSIGN, OP_XOR_ASSIGN
} Operator;

/* AST node kind enumeration */
typedef enum {
    /* Literals */
    AST_NULL,
    AST_BOOL,
    AST_NUM,
    AST_STR,
    AST_REGEXP,
    AST_IDENT,
    AST_THIS,

    /* Expressions */
    AST_BINOP,
    AST_UNARYOP,
    AST_ASSIGN,
    AST_TERNARY,
    AST_CALL,
    AST_NEW,
    AST_MEMBER,
    AST_SUBSCRIPT,
    AST_ARRAY,
    AST_OBJECT,
    AST_PROP,
    AST_SEQ,
    AST_FUNC_EXPR,

    /* Statements */
    AST_BLOCK,
    AST_VAR,
    AST_VARDECL,
    AST_EMPTY,
    AST_EXPR_STMT,
    AST_IF,
    AST_WHILE,
    AST_DO_WHILE,
    AST_FOR,
    AST_FOR_IN,
    AST_CONTINUE,
    AST_BREAK,
    AST_RETURN,
    AST_WITH,
    AST_SWITCH,
    AST_CASE,
    AST_DEFAULT,
    AST_THROW,
    AST_TRY,
    AST_CATCH,
    AST_FINALLY,
    AST_DEBUGGER,
    AST_LABEL,

    /* Declarations */
    AST_FUNC_DECL,

    /* Top-level */
    AST_PROGRAM
} AstKind;

/* Property kind for object literals */
typedef enum {
    PROP_INIT,      /* key: value */
    PROP_GET,       /* get key() { ... } */
    PROP_SET        /* set key(v) { ... } */
} PropKind;

/* AST node structure - tagged union */
struct AstNode {
    AstKind kind;
    int lineno;
    union {
        /* AST_BOOL */
        struct { int value; } bool_lit;

        /* AST_NUM */
        struct { double value; char *raw; } num_lit;

        /* AST_STR */
        struct { char *value; } str_lit;

        /* AST_REGEXP */
        struct { char *pattern; char *flags; } regexp_lit;

        /* AST_IDENT */
        struct { char *name; } ident;

        /* AST_BINOP */
        struct { Operator op; AstNode *left; AstNode *right; } binop;

        /* AST_UNARYOP */
        struct { Operator op; AstNode *operand; } unaryop;

        /* AST_ASSIGN */
        struct { Operator op; AstNode *left; AstNode *right; } assign;

        /* AST_TERNARY */
        struct { AstNode *cond; AstNode *then_expr; AstNode *else_expr; } ternary;

        /* AST_CALL */
        struct { AstNode *callee; AstList *args; } call;

        /* AST_NEW */
        struct { AstNode *callee; AstList *args; } new_expr;

        /* AST_MEMBER */
        struct { AstNode *object; char *property; } member;

        /* AST_SUBSCRIPT */
        struct { AstNode *object; AstNode *index; } subscript;

        /* AST_ARRAY */
        struct { AstList *elements; } array;

        /* AST_OBJECT */
        struct { AstList *properties; } object;

        /* AST_PROP */
        struct { PropKind kind; AstNode *key; AstNode *value; } prop;

        /* AST_SEQ (comma expression) */
        struct { AstList *exprs; } seq;

        /* AST_FUNC_EXPR, AST_FUNC_DECL */
        struct { char *name; AstList *params; AstNode *body; } func;

        /* AST_BLOCK */
        struct { AstList *stmts; } block;

        /* AST_VAR */
        struct { AstList *decls; } var;

        /* AST_VARDECL */
        struct { char *name; AstNode *init; } vardecl;

        /* AST_EXPR_STMT */
        struct { AstNode *expr; } expr_stmt;

        /* AST_IF */
        struct { AstNode *cond; AstNode *then_stmt; AstNode *else_stmt; } if_stmt;

        /* AST_WHILE */
        struct { AstNode *cond; AstNode *body; } while_stmt;

        /* AST_DO_WHILE */
        struct { AstNode *body; AstNode *cond; } do_while_stmt;

        /* AST_FOR */
        struct { AstNode *init; AstNode *cond; AstNode *update; AstNode *body; } for_stmt;

        /* AST_FOR_IN */
        struct { AstNode *left; AstNode *right; AstNode *body; } for_in_stmt;

        /* AST_CONTINUE, AST_BREAK */
        struct { char *label; } jump;

        /* AST_RETURN */
        struct { AstNode *value; } return_stmt;

        /* AST_WITH */
        struct { AstNode *object; AstNode *body; } with_stmt;

        /* AST_SWITCH */
        struct { AstNode *expr; AstList *cases; } switch_stmt;

        /* AST_CASE */
        struct { AstNode *test; AstList *stmts; } case_clause;

        /* AST_DEFAULT */
        struct { AstList *stmts; } default_clause;

        /* AST_THROW */
        struct { AstNode *value; } throw_stmt;

        /* AST_TRY */
        struct { AstNode *block; AstNode *catch_clause; AstNode *finally_clause; } try_stmt;

        /* AST_CATCH */
        struct { char *param; AstNode *body; } catch_clause;

        /* AST_FINALLY */
        struct { AstNode *body; } finally_clause;

        /* AST_LABEL */
        struct { char *label; AstNode *stmt; } label_stmt;

        /* AST_PROGRAM */
        struct { AstList *body; } program;
    } data;
};

/* Dynamic list of AST nodes */
struct AstList {
    AstNode **items;
    int count;
    int capacity;
};

/* List operations */
AstList *ast_list_new(void);
void ast_list_append(AstList *list, AstNode *node);
AstList *ast_list_single(AstNode *node);

/* Node constructors - Literals */
AstNode *ast_null(void);
AstNode *ast_bool(int value);
AstNode *ast_num(double value, char *raw);
AstNode *ast_str(char *value);
AstNode *ast_regexp(char *pattern, char *flags);
AstNode *ast_ident(char *name);
AstNode *ast_this(void);

/* Node constructors - Expressions */
AstNode *ast_binop(Operator op, AstNode *left, AstNode *right);
AstNode *ast_unaryop(Operator op, AstNode *operand);
AstNode *ast_assign(Operator op, AstNode *left, AstNode *right);
AstNode *ast_ternary(AstNode *cond, AstNode *then_expr, AstNode *else_expr);
AstNode *ast_call(AstNode *callee, AstList *args);
AstNode *ast_new(AstNode *callee, AstList *args);
AstNode *ast_member(AstNode *object, char *property);
AstNode *ast_subscript(AstNode *object, AstNode *index);
AstNode *ast_array(AstList *elements);
AstNode *ast_object(AstList *properties);
AstNode *ast_prop(PropKind kind, AstNode *key, AstNode *value);
AstNode *ast_seq(AstList *exprs);
AstNode *ast_func_expr(char *name, AstList *params, AstNode *body);

/* Node constructors - Statements */
AstNode *ast_block(AstList *stmts);
AstNode *ast_var(AstList *decls);
AstNode *ast_vardecl(char *name, AstNode *init);
AstNode *ast_empty(void);
AstNode *ast_expr_stmt(AstNode *expr);
AstNode *ast_if(AstNode *cond, AstNode *then_stmt, AstNode *else_stmt);
AstNode *ast_while(AstNode *cond, AstNode *body);
AstNode *ast_do_while(AstNode *body, AstNode *cond);
AstNode *ast_for(AstNode *init, AstNode *cond, AstNode *update, AstNode *body);
AstNode *ast_for_in(AstNode *left, AstNode *right, AstNode *body);
AstNode *ast_continue(char *label);
AstNode *ast_break(char *label);
AstNode *ast_return(AstNode *value);
AstNode *ast_with(AstNode *object, AstNode *body);
AstNode *ast_switch(AstNode *expr, AstList *cases);
AstNode *ast_case(AstNode *test, AstList *stmts);
AstNode *ast_default(AstList *stmts);
AstNode *ast_throw(AstNode *value);
AstNode *ast_try(AstNode *block, AstNode *catch_clause, AstNode *finally_clause);
AstNode *ast_catch(char *param, AstNode *body);
AstNode *ast_finally(AstNode *body);
AstNode *ast_debugger(void);
AstNode *ast_label(char *label, AstNode *stmt);

/* Node constructors - Declarations */
AstNode *ast_func_decl(char *name, AstList *params, AstNode *body);

/* Node constructors - Top-level */
AstNode *ast_program(AstList *body);

/* Utility */
void ast_print(AstNode *node, int indent);
const char *ast_kind_name(AstKind kind);
const char *op_name(Operator op);

#endif /* AST_H */
