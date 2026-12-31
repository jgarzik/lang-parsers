/*
 * ast.h - Python 3.12 Abstract Syntax Tree definitions
 *
 * Tagged-union AST covering Python 3.12 syntax (PEP 526, PEP 570, PEP 572,
 * PEP 614, PEP 634, PEP 646, PEP 654, PEP 695, PEP 701). Line numbers are
 * captured automatically via lex_lineno.
 */

#ifndef PYTHON_AST_H
#define PYTHON_AST_H

#include <stdio.h>
#include <stdlib.h>

extern int lex_lineno;
extern int lex_col;
extern const char *lex_filename;

typedef struct AstNode AstNode;
typedef struct AstList AstList;

/* ========== Operator Types ========== */

typedef enum {
    /* Binary operators */
    OP_ADD, OP_SUB, OP_MUL, OP_DIV, OP_MOD, OP_POW, OP_FLOORDIV, OP_MATMUL,
    OP_LSHIFT, OP_RSHIFT, OP_BITOR, OP_BITXOR, OP_BITAND,
    /* Boolean operators */
    OP_AND, OP_OR,
    /* Unary operators */
    OP_NOT, OP_UADD, OP_USUB, OP_INVERT,
    /* Comparison operators */
    OP_EQ, OP_NE, OP_LT, OP_LE, OP_GT, OP_GE, OP_IS, OP_ISNOT, OP_IN, OP_NOTIN
} Operator;

/* ========== AST Node Kind ========== */

typedef enum {
    /* Literals */
    AST_INT, AST_FLOAT, AST_COMPLEX, AST_STRING, AST_BOOL, AST_NONE,
    AST_ELLIPSIS,
    /* Expressions */
    AST_NAME, AST_BINOP, AST_UNARYOP, AST_COMPARE, AST_BOOLOP,
    AST_CALL, AST_SUBSCRIPT, AST_ATTRIBUTE, AST_SLICE,
    AST_LIST, AST_TUPLE, AST_DICT, AST_SET,
    AST_LISTCOMP, AST_DICTCOMP, AST_SETCOMP, AST_GENEXP,
    AST_LAMBDA, AST_IFEXP, AST_STARRED, AST_AWAIT, AST_YIELD, AST_YIELDFROM,
    AST_NAMEDEXPR, AST_STRCONCAT, AST_KEYWORD, AST_KWARG,
    AST_JOINEDSTR, AST_FORMATTEDVALUE,
    /* Statements */
    AST_EXPR_STMT, AST_ASSIGN, AST_AUGASSIGN, AST_ANNASSIGN,
    AST_DEL, AST_PASS, AST_BREAK, AST_CONTINUE,
    AST_RETURN, AST_RAISE, AST_GLOBAL, AST_NONLOCAL, AST_ASSERT,
    AST_IMPORT, AST_IMPORTFROM, AST_ALIAS,
    AST_IF, AST_ELIF, AST_WHILE, AST_FOR, AST_TRY, AST_TRY_STAR, AST_EXCEPT,
    AST_WITH, AST_WITHITEM,
    AST_FUNCDEF, AST_CLASSDEF, AST_DECORATED, AST_ASYNC,
    AST_PARAM, AST_PARAM_STAR, AST_PARAM_KWARGS, AST_PARAM_POSONLY,
    /* Type parameters & aliases (PEP 695) */
    AST_TYPEALIAS, AST_TYPEVAR, AST_TYPEVARTUPLE, AST_PARAMSPEC,
    /* Structural pattern matching (PEP 634) */
    AST_MATCH, AST_MATCH_CASE,
    AST_MATCH_VALUE, AST_MATCH_SINGLETON, AST_MATCH_SEQUENCE,
    AST_MATCH_MAPPING, AST_MATCH_CLASS, AST_MATCH_STAR,
    AST_MATCH_AS, AST_MATCH_OR,
    /* Comprehension parts */
    AST_COMPREHENSION, AST_COMPIF,
    /* Temporary trailer nodes */
    AST_TRAILER_CALL, AST_TRAILER_SUBSCRIPT, AST_TRAILER_ATTR,
    /* Module */
    AST_MODULE, AST_STMTLIST
} AstKind;

/* ========== AST List ========== */

struct AstList {
    AstNode **items;
    int count;
    int capacity;
    struct AstList *next_alloc;
};

/* ========== AST Node ========== */

struct AstNode {
    AstKind kind;
    int lineno;
    union {
        /* Literals */
        unsigned long long int_val;
        double float_val;
        char *str_val;
        int bool_val;

        /* Name */
        struct { char *id; } name;

        /* Binary op */
        struct { Operator op; AstNode *left; AstNode *right; } binop;

        /* Unary op */
        struct { Operator op; AstNode *operand; } unaryop;

        /* Flat chained comparison (e.g. a < b < c) */
        struct {
            AstNode *left;
            Operator *ops;
            AstList *comparators;
            int op_count;
            int op_cap;
        } compare;

        /* Bool op */
        struct { Operator op; AstNode *left; AstNode *right; } boolop;

        /* Call */
        struct { AstNode *func; AstList *args; } call;

        /* Subscript */
        struct { AstNode *value; AstNode *slice; } subscript;

        /* Attribute */
        struct { AstNode *value; char *attr; } attribute;

        /* Slice */
        struct { AstNode *lower; AstNode *upper; AstNode *step; } slice;

        /* List / Tuple / Set */
        struct { AstList *elts; } list;

        /* Dict (NULL key marks **mapping unpacking) */
        struct { AstList *keys; AstList *values; } dict;

        /* List/Set/Gen comprehension */
        struct { AstNode *elt; AstNode *comp; } comp;

        /* Dict comprehension */
        struct { AstNode *key; AstNode *value; AstNode *comp; } dictcomp;

        /* Lambda */
        struct { AstList *params; AstNode *body; } lambda;

        /* Conditional expression (body if test else orelse) */
        struct { AstNode *test; AstNode *body; AstNode *orelse; } ifexp;

        /* Starred */
        struct { AstNode *value; } starred;

        /* Await / Yield / YieldFrom */
        struct { AstNode *value; } awaityield;

        /* Named expression (target := value) */
        struct { AstNode *target; AstNode *value; } namedexpr;

        /* Adjacent string concatenation */
        struct { AstNode *left; AstNode *right; } strconcat;

        /* Keyword argument */
        struct { char *arg; AstNode *value; } keyword;

        /* PEP 701 f-string (JoinedStr / FormattedValue) */
        struct { AstList *values; } joinedstr;
        struct {
            AstNode *value;
            char conversion;
            int debug_eq;
            AstNode *format_spec;
        } formattedvalue;

        /* Expression statement */
        struct { AstNode *value; } expr_stmt;

        /* Assignment (supports chained a = b = expr) */
        struct { AstList *targets; AstNode *value; } assign;

        /* Augmented assignment */
        struct { AstNode *target; Operator op; AstNode *value; } augassign;

        /* Annotated assignment (PEP 526) */
        struct {
            AstNode *target;
            AstNode *annotation;
            AstNode *value;
        } annassign;

        /* Del */
        struct { AstList *targets; } del;

        /* Return */
        struct { AstNode *value; } ret;

        /* Raise */
        struct { AstNode *exc; AstNode *cause; } raise;

        /* Global / Nonlocal */
        struct { AstList *names; } globalnonlocal;

        /* Assert */
        struct { AstNode *test; AstNode *msg; } assert_stmt;

        /* Import */
        struct { AstList *names; } import;

        /* Import from */
        struct { AstNode *module; AstList *names; int level; } importfrom;

        /* Alias */
        struct { AstNode *name; char *asname; } alias;

        /* If statement */
        struct {
            AstNode *test;
            AstNode *body;
            AstList *elifs;
            AstNode *orelse;
        } if_stmt;

        /* Elif */
        struct { AstNode *test; AstNode *body; } elif;

        /* While */
        struct { AstNode *test; AstNode *body; AstNode *orelse; } while_stmt;

        /* For */
        struct {
            AstNode *target;
            AstNode *iter;
            AstNode *body;
            AstNode *orelse;
        } for_stmt;

        /* Try */
        struct {
            AstNode *body;
            AstList *handlers;
            AstNode *orelse;
            AstNode *finalbody;
        } try_stmt;

        /* Except handler */
        struct { AstNode *type; char *name; AstNode *body; } except;

        /* With */
        struct { AstList *items; AstNode *body; } with_stmt;

        /* With item */
        struct { AstNode *context; AstNode *var; } withitem;

        /* Function def */
        struct {
            char *name;
            AstList *type_params;
            AstList *params;
            AstNode *returns;
            AstNode *body;
        } funcdef;

        /* Class def */
        struct {
            char *name;
            AstList *type_params;
            AstList *bases;
            AstNode *body;
        } classdef;

        /* PEP 695 type alias & type parameters */
        struct {
            char *name;
            AstList *type_params;
            AstNode *value;
        } typealias;
        struct {
            char *name;
            AstNode *bound;
        } typeparam;

        /* PEP 634 structural pattern matching */
        struct {
            AstNode *subject;
            AstList *cases;
        } match_stmt;
        struct {
            AstNode *pattern;
            AstNode *guard;
            AstNode *body;
        } match_case;
        struct {
            AstList *keys;
            AstList *patterns;
            char *rest;
        } match_mapping;
        struct {
            AstNode *cls;
            AstList *patterns;
            AstList *kwd_attrs;
            AstList *kwd_patterns;
        } match_class;
        struct {
            AstNode *pattern;
            char *name;
        } match_as;

        /* Decorated */
        struct { AstList *decorators; AstNode *def; } decorated;

        /* Async */
        struct { AstNode *stmt; } async;

        /* Parameter */
        struct {
            char *name;
            AstNode *annotation;
            AstNode *default_val;
            int is_star;
            int is_kwargs;
        } param;

        /* Comprehension generator */
        struct {
            AstNode *target;
            AstNode *iter;
            AstNode *next;
            int is_async;
        } comprehension;

        /* Comp if */
        struct { AstNode *test; AstNode *next; } compif;

        /* Temporary trailers */
        struct { AstList *args; } trailer_call;
        struct { AstList *slice; } trailer_subscript;
        struct { char *attr; } trailer_attr;

        /* Module / statement list */
        struct { AstList *body; } module;
    } data;
};

/* ========== Arena & String Helpers ========== */

char *ast_strdup(const char *s);
void ast_free_all(void);

/* ========== List Functions ========== */

AstList *ast_list_new(void);
void ast_list_append(AstList *list, AstNode *node);
void ast_list_prepend(AstList *list, AstNode *node);
AstList *ast_list_single(AstNode *node);
void ast_list_free(AstList *list);

/* ========== Helper Functions ========== */

AstNode *ast_apply_trailers(AstNode *atom, AstList *trailers);
AstNode *ast_dict_add(AstNode *dict, AstNode *key, AstNode *value);

/* ========== Literal Constructors ========== */

AstNode *ast_int(unsigned long long value);
AstNode *ast_float(double value);
AstNode *ast_complex(double imag);
AstNode *ast_string(const char *value);
AstNode *ast_bool(int value);
AstNode *ast_none(void);
AstNode *ast_ellipsis(void);

/* ========== Expression Constructors ========== */

AstNode *ast_name(const char *id);
AstNode *ast_binop(Operator op, AstNode *left, AstNode *right);
AstNode *ast_unaryop(Operator op, AstNode *operand);
AstNode *ast_compare_new(AstNode *left, Operator op, AstNode *right);
AstNode *ast_compare_append(AstNode *cmp, Operator op, AstNode *right);
AstNode *ast_boolop(Operator op, AstNode *left, AstNode *right);
AstNode *ast_call(AstNode *func, AstList *args);
AstNode *ast_subscript(AstNode *value, AstNode *slice);
AstNode *ast_attribute(AstNode *value, const char *attr);
AstNode *ast_slice(AstNode *lower, AstNode *upper, AstNode *step);
AstNode *ast_list(AstList *elts);
AstNode *ast_tuple(AstList *elts);
AstNode *ast_dict(AstList *keys, AstList *values);
AstNode *ast_set(AstList *elts);
AstNode *ast_listcomp(AstNode *elt, AstNode *comp);
AstNode *ast_dictcomp(AstNode *key, AstNode *value, AstNode *comp);
AstNode *ast_setcomp(AstNode *elt, AstNode *comp);
AstNode *ast_genexp(AstNode *elt, AstNode *comp);
AstNode *ast_lambda(AstList *params, AstNode *body);
AstNode *ast_ifexp(AstNode *test, AstNode *body, AstNode *orelse);
AstNode *ast_starred(AstNode *value);
AstNode *ast_await(AstNode *value);
AstNode *ast_yield(AstNode *value);
AstNode *ast_yieldfrom(AstNode *value);
AstNode *ast_namedexpr(AstNode *target, AstNode *value);
AstNode *ast_strconcat(AstNode *left, AstNode *right);
AstNode *ast_keyword(const char *arg, AstNode *value);
AstNode *ast_kwarg(AstNode *value);
AstNode *ast_joinedstr(AstList *values);
AstNode *ast_formattedvalue(AstNode *value, char conversion,
                            int debug_eq, AstNode *format_spec);

/* ========== Statement Constructors ========== */

AstNode *ast_expr_stmt(AstNode *value);
AstNode *ast_assign(AstList *targets, AstNode *value);
AstNode *ast_augassign(AstNode *target, Operator op, AstNode *value);
AstNode *ast_annassign(AstNode *target, AstNode *annotation, AstNode *value);
AstNode *ast_del(AstList *targets);
AstNode *ast_pass(void);
AstNode *ast_break(void);
AstNode *ast_continue(void);
AstNode *ast_return(AstNode *value);
AstNode *ast_raise(AstNode *exc, AstNode *cause);
AstNode *ast_global(AstList *names);
AstNode *ast_nonlocal(AstList *names);
AstNode *ast_assert(AstNode *test, AstNode *msg);
AstNode *ast_import(AstList *names);
AstNode *ast_importfrom(AstNode *module, AstList *names, int level);
AstNode *ast_alias(AstNode *name, const char *asname);

/* ========== Compound Statement Constructors ========== */

AstNode *ast_if(AstNode *test, AstNode *body, AstList *elifs, AstNode *orelse);
AstNode *ast_elif(AstNode *test, AstNode *body);
AstNode *ast_while(AstNode *test, AstNode *body, AstNode *orelse);
AstNode *ast_for(AstNode *target, AstNode *iter,
                 AstNode *body, AstNode *orelse);
AstNode *ast_try(AstNode *body, AstList *handlers,
                 AstNode *orelse, AstNode *finalbody);
AstNode *ast_try_star(AstNode *body, AstList *handlers,
                      AstNode *orelse, AstNode *finalbody);
AstNode *ast_except(AstNode *type, const char *name, AstNode *body);
AstNode *ast_with(AstList *items, AstNode *body);
AstNode *ast_withitem(AstNode *context, AstNode *var);
AstNode *ast_funcdef(const char *name, AstList *type_params, AstList *params,
                     AstNode *returns, AstNode *body);
AstNode *ast_classdef(const char *name, AstList *type_params,
                      AstList *bases, AstNode *body);
AstNode *ast_decorated(AstList *decorators, AstNode *def);
AstNode *ast_async(AstNode *stmt);

/* ========== Type Parameter & Alias Constructors (PEP 695) ========== */

AstNode *ast_typealias(const char *name, AstList *type_params, AstNode *value);
AstNode *ast_typevar(const char *name, AstNode *bound);
AstNode *ast_typevartuple(const char *name);
AstNode *ast_paramspec(const char *name);

/* ========== Pattern Matching Constructors (PEP 634) ========== */

AstNode *ast_match(AstNode *subject, AstList *cases);
AstNode *ast_match_case(AstNode *pattern, AstNode *guard, AstNode *body);
AstNode *ast_match_value(AstNode *value);
AstNode *ast_match_singleton(AstNode *value);
AstNode *ast_match_sequence(AstList *patterns);
AstNode *ast_match_mapping(AstList *keys, AstList *patterns, const char *rest);
AstNode *ast_match_class(AstNode *cls, AstList *patterns,
                         AstList *kwd_attrs, AstList *kwd_patterns);
AstNode *ast_match_star(const char *name);
AstNode *ast_match_as(AstNode *pattern, const char *name);
AstNode *ast_match_or(AstList *patterns);

/* ========== Parameter Constructors ========== */

AstNode *ast_param(const char *name, AstNode *annotation,
                   AstNode *default_val);
AstNode *ast_param_star(const char *name, AstNode *annotation);
AstNode *ast_param_kwargs(const char *name, AstNode *annotation);
AstNode *ast_param_posonly(void);

/* ========== Comprehension & Trailer Constructors ========== */

AstNode *ast_comprehension(AstNode *target, AstNode *iter,
                           AstNode *next, int is_async);
AstNode *ast_compif(AstNode *test, AstNode *next);
AstNode *ast_trailer_call(AstList *args);
AstNode *ast_trailer_subscript(AstList *slice);
AstNode *ast_trailer_attr(const char *attr);

/* ========== Module / Stmtlist ========== */

AstNode *ast_module(AstList *body);
AstNode *ast_stmtlist(AstList *stmts);

/* ========== Memory & Output ========== */

void ast_free(AstNode *node);
void ast_print(AstNode *node, int indent);
void ast_print_dot(AstNode *node, FILE *out);
const char *ast_kind_name(AstKind kind);
const char *op_name(Operator op);

#endif /* PYTHON_AST_H */
