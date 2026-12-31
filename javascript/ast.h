/*
 * ast.h - Abstract Syntax Tree definitions for JavaScript ES5.1
 *
 * Tagged-union AST for ECMA-262 5.1 syntax.
 */

#ifndef JS_AST_H
#define JS_AST_H

#include <stddef.h>
#include <stdio.h>

extern int lex_lineno;
extern int lex_col;
extern const char *lex_filename;

typedef struct AstNode AstNode;
typedef struct AstList AstList;

/* ========== Operator Enumeration ========== */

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
    /* Increment / Decrement */
    OP_PREINC, OP_PREDEC, OP_POSTINC, OP_POSTDEC,
    /* Assignment */
    OP_ASSIGN,
    OP_ADD_ASSIGN, OP_SUB_ASSIGN, OP_MUL_ASSIGN, OP_DIV_ASSIGN, OP_MOD_ASSIGN,
    OP_SHL_ASSIGN, OP_SHR_ASSIGN, OP_USHR_ASSIGN,
    OP_AND_ASSIGN, OP_OR_ASSIGN, OP_XOR_ASSIGN
} Operator;

/* ========== AST Node Kind ========== */

typedef enum {
    /* Literals */
    AST_NULL, AST_BOOL, AST_NUM, AST_STR, AST_REGEXP, AST_IDENT, AST_THIS,
    AST_ELISION,

    /* Expressions */
    AST_BINOP, AST_UNARYOP, AST_ASSIGN, AST_TERNARY, AST_CALL, AST_NEW,
    AST_MEMBER, AST_SUBSCRIPT, AST_ARRAY, AST_OBJECT, AST_PROP, AST_SEQ,
    AST_FUNC_EXPR,

    /* Statements */
    AST_BLOCK, AST_VAR, AST_VARDECL, AST_EMPTY, AST_EXPR_STMT,
    AST_IF, AST_WHILE, AST_DO_WHILE, AST_FOR, AST_FOR_IN,
    AST_CONTINUE, AST_BREAK, AST_RETURN, AST_WITH,
    AST_SWITCH, AST_CASE, AST_DEFAULT, AST_THROW,
    AST_TRY, AST_CATCH, AST_FINALLY, AST_DEBUGGER, AST_LABEL,

    /* Declarations & Program */
    AST_FUNC_DECL,
    AST_PROGRAM
} AstKind;

/* Object property assignment kind (ES5.1 11.1.5) */
typedef enum {
    PROP_INIT,
    PROP_GET,
    PROP_SET
} PropKind;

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
        struct { int value; } bool_lit;
        struct { double value; char *raw; } num_lit;
        struct { char *value; } str_lit;
        struct { char *pattern; char *flags; } regexp_lit;
        struct { char *name; } ident;
        struct { Operator op; AstNode *left; AstNode *right; } binop;
        struct { Operator op; AstNode *operand; } unaryop;
        struct { Operator op; AstNode *left; AstNode *right; } assign;
        struct {
            AstNode *cond;
            AstNode *then_expr;
            AstNode *else_expr;
        } ternary;
        struct { AstNode *callee; AstList *args; } call;
        struct { AstNode *callee; AstList *args; } new_expr;
        struct { AstNode *object; char *property; } member;
        struct { AstNode *object; AstNode *index; } subscript;
        struct { AstList *elements; } array;
        struct { AstList *properties; } object;
        struct { PropKind kind; AstNode *key; AstNode *value; } prop;
        struct { AstList *exprs; } seq;
        struct { char *name; AstList *params; AstNode *body; } func;
        struct { AstList *stmts; } block;
        struct { AstList *decls; } var;
        struct { char *name; AstNode *init; } vardecl;
        struct { AstNode *expr; } expr_stmt;
        struct {
            AstNode *cond;
            AstNode *then_stmt;
            AstNode *else_stmt;
        } if_stmt;
        struct { AstNode *cond; AstNode *body; } while_stmt;
        struct { AstNode *body; AstNode *cond; } do_while_stmt;
        struct {
            AstNode *init;
            AstNode *cond;
            AstNode *update;
            AstNode *body;
        } for_stmt;
        struct { AstNode *left; AstNode *right; AstNode *body; } for_in_stmt;
        struct { char *label; } jump;
        struct { AstNode *value; } return_stmt;
        struct { AstNode *object; AstNode *body; } with_stmt;
        struct { AstNode *expr; AstList *cases; } switch_stmt;
        struct { AstNode *test; AstList *stmts; } case_clause;
        struct { AstList *stmts; } default_clause;
        struct { AstNode *value; } throw_stmt;
        struct {
            AstNode *block;
            AstNode *catch_clause;
            AstNode *finally_clause;
        } try_stmt;
        struct { char *param; AstNode *body; } catch_clause;
        struct { AstNode *body; } finally_clause;
        struct { char *label; AstNode *stmt; } label_stmt;
        struct { AstList *body; } program;
    } data;
};

/* ========== List Operations ========== */

AstList *ast_list_new(void);
void ast_list_append(AstList *list, AstNode *node);
void ast_list_append_list(AstList *dst, AstList *src);
AstList *ast_list_single(AstNode *node);
void ast_list_free(AstList *list);

/* ========== Constructors ========== */

AstNode *ast_null(void);
AstNode *ast_elision(void);
AstNode *ast_bool(int value);
AstNode *ast_num(double value, const char *raw);
AstNode *ast_str(const char *value);
AstNode *ast_regexp(const char *pattern, const char *flags);
AstNode *ast_ident(const char *name);
AstNode *ast_this(void);

AstNode *ast_binop(Operator op, AstNode *left, AstNode *right);
AstNode *ast_unaryop(Operator op, AstNode *operand);
AstNode *ast_assign(Operator op, AstNode *left, AstNode *right);
AstNode *ast_ternary(AstNode *cond, AstNode *then_expr, AstNode *else_expr);
AstNode *ast_call(AstNode *callee, AstList *args);
AstNode *ast_new(AstNode *callee, AstList *args);
AstNode *ast_member(AstNode *object, const char *property);
AstNode *ast_subscript(AstNode *object, AstNode *index);
AstNode *ast_array(AstList *elements);
AstNode *ast_object(AstList *properties);
AstNode *ast_prop(PropKind kind, AstNode *key, AstNode *value);
AstNode *ast_seq(AstList *exprs);
AstNode *ast_func_expr(const char *name, AstList *params, AstNode *body);

AstNode *ast_block(AstList *stmts);
AstNode *ast_var(AstList *decls);
AstNode *ast_vardecl(const char *name, AstNode *init);
AstNode *ast_empty(void);
AstNode *ast_expr_stmt(AstNode *expr);
AstNode *ast_if(AstNode *cond, AstNode *then_stmt, AstNode *else_stmt);
AstNode *ast_while(AstNode *cond, AstNode *body);
AstNode *ast_do_while(AstNode *body, AstNode *cond);
AstNode *ast_for(AstNode *init, AstNode *cond,
                 AstNode *update, AstNode *body);
AstNode *ast_for_in(AstNode *left, AstNode *right, AstNode *body);
AstNode *ast_continue(const char *label);
AstNode *ast_break(const char *label);
AstNode *ast_return(AstNode *value);
AstNode *ast_with(AstNode *object, AstNode *body);
AstNode *ast_switch(AstNode *expr, AstList *cases);
AstNode *ast_case(AstNode *test, AstList *stmts);
AstNode *ast_default(AstList *stmts);
AstNode *ast_throw(AstNode *value);
AstNode *ast_try(AstNode *block, AstNode *catch_clause,
                 AstNode *finally_clause);
AstNode *ast_catch(const char *param, AstNode *body);
AstNode *ast_finally(AstNode *body);
AstNode *ast_debugger(void);
AstNode *ast_label(const char *label, AstNode *stmt);
AstNode *ast_func_decl(const char *name, AstList *params, AstNode *body);
AstNode *ast_program(AstList *body);

/* ========== Memory & Output ========== */

void ast_free(AstNode *node);
void ast_print(AstNode *node, int indent);
void ast_print_dot(AstNode *node, FILE *out);
const char *ast_kind_name(AstKind kind);
const char *op_name(Operator op);

#endif /* JS_AST_H */
