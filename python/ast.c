/*
 * ast.c - Python 3.9 AST Implementation
 */

#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include "ast.h"

/* ========== Helper Macros ========== */

static AstNode *alloc_node(AstKind kind) {
    AstNode *n = (AstNode *)calloc(1, sizeof(AstNode));
    if (!n) { fprintf(stderr, "Out of memory\n"); exit(1); }
    n->kind = kind;
    n->lineno = lex_lineno;
    return n;
}

static char *dup_str(const char *s) {
    return s ? strdup(s) : NULL;
}

/* ========== List Functions ========== */

AstList *ast_list_new(void) {
    AstList *l = (AstList *)calloc(1, sizeof(AstList));
    if (!l) { fprintf(stderr, "Out of memory\n"); exit(1); }
    l->items = NULL;
    l->count = 0;
    l->capacity = 0;
    return l;
}

void ast_list_append(AstList *list, AstNode *node) {
    if (!list) return;
    if (list->count >= list->capacity) {
        int new_cap = list->capacity ? list->capacity * 2 : 4;
        list->items = (AstNode **)realloc(list->items, new_cap * sizeof(AstNode *));
        if (!list->items) { fprintf(stderr, "Out of memory\n"); exit(1); }
        list->capacity = new_cap;
    }
    list->items[list->count++] = node;
}

void ast_list_append_list(AstList *list, AstList *other) {
    if (!list || !other) return;
    for (int i = 0; i < other->count; i++) {
        ast_list_append(list, other->items[i]);
    }
}

AstList *ast_list_single(AstNode *node) {
    AstList *l = ast_list_new();
    ast_list_append(l, node);
    return l;
}

/* ========== Helper Functions ========== */

AstNode *ast_list_to_expr(AstList *list) {
    if (!list || list->count == 0) return ast_tuple(ast_list_new());
    if (list->count == 1) return list->items[0];
    return ast_tuple(list);
}

AstNode *ast_apply_trailers(AstNode *atom, AstList *trailers) {
    AstNode *result = atom;
    for (int i = 0; i < trailers->count; i++) {
        AstNode *t = trailers->items[i];
        switch (t->kind) {
        case AST_TRAILER_CALL:
            result = ast_call(result, t->data.trailer_call.args);
            break;
        case AST_TRAILER_SUBSCRIPT: {
            AstList *sl = t->data.trailer_subscript.slice;
            AstNode *slice = (sl->count == 1) ? sl->items[0] : ast_tuple(sl);
            result = ast_subscript(result, slice);
            break;
        }
        case AST_TRAILER_ATTR:
            result = ast_attribute(result, t->data.trailer_attr.attr);
            break;
        default:
            break;
        }
    }
    return result;
}

AstNode *ast_dict_add(AstNode *dict, AstNode *key, AstNode *value) {
    if (dict && dict->kind == AST_DICT) {
        ast_list_append(dict->data.dict.keys, key);
        ast_list_append(dict->data.dict.values, value);
    }
    return dict;
}

/* ========== Literal Constructors ========== */

AstNode *ast_int(int value) {
    AstNode *n = alloc_node(AST_INT);
    n->data.int_val = value;
    return n;
}

AstNode *ast_float(double value) {
    AstNode *n = alloc_node(AST_FLOAT);
    n->data.float_val = value;
    return n;
}

AstNode *ast_string(const char *value) {
    AstNode *n = alloc_node(AST_STRING);
    n->data.str_val = dup_str(value);
    return n;
}

AstNode *ast_bool(int value) {
    AstNode *n = alloc_node(AST_BOOL);
    n->data.bool_val = value;
    return n;
}

AstNode *ast_none(void) {
    return alloc_node(AST_NONE);
}

AstNode *ast_ellipsis(void) {
    return alloc_node(AST_ELLIPSIS);
}

/* ========== Expression Constructors ========== */

AstNode *ast_name(const char *id) {
    AstNode *n = alloc_node(AST_NAME);
    n->data.name.id = dup_str(id);
    return n;
}

AstNode *ast_binop(Operator op, AstNode *left, AstNode *right) {
    AstNode *n = alloc_node(AST_BINOP);
    n->data.binop.op = op;
    n->data.binop.left = left;
    n->data.binop.right = right;
    return n;
}

AstNode *ast_unaryop(Operator op, AstNode *operand) {
    AstNode *n = alloc_node(AST_UNARYOP);
    n->data.unaryop.op = op;
    n->data.unaryop.operand = operand;
    return n;
}

AstNode *ast_compare(AstNode *left, Operator op, AstNode *right) {
    AstNode *n = alloc_node(AST_COMPARE);
    n->data.compare.left = left;
    n->data.compare.op = op;
    n->data.compare.right = right;
    return n;
}

AstNode *ast_boolop(Operator op, AstNode *left, AstNode *right) {
    AstNode *n = alloc_node(AST_BOOLOP);
    n->data.boolop.op = op;
    n->data.boolop.left = left;
    n->data.boolop.right = right;
    return n;
}

AstNode *ast_call(AstNode *func, AstList *args) {
    AstNode *n = alloc_node(AST_CALL);
    n->data.call.func = func;
    n->data.call.args = args ? args : ast_list_new();
    return n;
}

AstNode *ast_subscript(AstNode *value, AstNode *slice) {
    AstNode *n = alloc_node(AST_SUBSCRIPT);
    n->data.subscript.value = value;
    n->data.subscript.slice = slice;
    return n;
}

AstNode *ast_attribute(AstNode *value, const char *attr) {
    AstNode *n = alloc_node(AST_ATTRIBUTE);
    n->data.attribute.value = value;
    n->data.attribute.attr = dup_str(attr);
    return n;
}

AstNode *ast_slice(AstNode *lower, AstNode *upper, AstNode *step) {
    AstNode *n = alloc_node(AST_SLICE);
    n->data.slice.lower = lower;
    n->data.slice.upper = upper;
    n->data.slice.step = step;
    return n;
}

AstNode *ast_list(AstList *elts) {
    AstNode *n = alloc_node(AST_LIST);
    n->data.list.elts = elts ? elts : ast_list_new();
    return n;
}

AstNode *ast_tuple(AstList *elts) {
    AstNode *n = alloc_node(AST_TUPLE);
    n->data.list.elts = elts ? elts : ast_list_new();
    return n;
}

AstNode *ast_dict(AstList *keys, AstList *values) {
    AstNode *n = alloc_node(AST_DICT);
    n->data.dict.keys = keys ? keys : ast_list_new();
    n->data.dict.values = values ? values : ast_list_new();
    return n;
}

AstNode *ast_set(AstList *elts) {
    AstNode *n = alloc_node(AST_SET);
    n->data.list.elts = elts ? elts : ast_list_new();
    return n;
}

AstNode *ast_listcomp(AstNode *elt, AstNode *comp) {
    AstNode *n = alloc_node(AST_LISTCOMP);
    n->data.comp.elt = elt;
    n->data.comp.comp = comp;
    return n;
}

AstNode *ast_dictcomp(AstNode *key, AstNode *value, AstNode *comp) {
    AstNode *n = alloc_node(AST_DICTCOMP);
    n->data.dictcomp.key = key;
    n->data.dictcomp.value = value;
    n->data.dictcomp.comp = comp;
    return n;
}

AstNode *ast_setcomp(AstNode *elt, AstNode *comp) {
    AstNode *n = alloc_node(AST_SETCOMP);
    n->data.comp.elt = elt;
    n->data.comp.comp = comp;
    return n;
}

AstNode *ast_genexp(AstNode *elt, AstNode *comp) {
    AstNode *n = alloc_node(AST_GENEXP);
    n->data.comp.elt = elt;
    n->data.comp.comp = comp;
    return n;
}

AstNode *ast_lambda(AstList *params, AstNode *body) {
    AstNode *n = alloc_node(AST_LAMBDA);
    n->data.lambda.params = params ? params : ast_list_new();
    n->data.lambda.body = body;
    return n;
}

AstNode *ast_ifexp(AstNode *test, AstNode *body, AstNode *orelse) {
    AstNode *n = alloc_node(AST_IFEXP);
    n->data.ifexp.test = test;
    n->data.ifexp.body = body;
    n->data.ifexp.orelse = orelse;
    return n;
}

AstNode *ast_starred(AstNode *value) {
    AstNode *n = alloc_node(AST_STARRED);
    n->data.starred.value = value;
    return n;
}

AstNode *ast_await(AstNode *value) {
    AstNode *n = alloc_node(AST_AWAIT);
    n->data.awaityield.value = value;
    return n;
}

AstNode *ast_yield(AstNode *value) {
    AstNode *n = alloc_node(AST_YIELD);
    n->data.awaityield.value = value;
    return n;
}

AstNode *ast_yieldfrom(AstNode *value) {
    AstNode *n = alloc_node(AST_YIELDFROM);
    n->data.awaityield.value = value;
    return n;
}

AstNode *ast_namedexpr(AstNode *target, AstNode *value) {
    AstNode *n = alloc_node(AST_NAMEDEXPR);
    n->data.namedexpr.target = target;
    n->data.namedexpr.value = value;
    return n;
}

AstNode *ast_strconcat(AstNode *left, AstNode *right) {
    AstNode *n = alloc_node(AST_STRCONCAT);
    n->data.strconcat.left = left;
    n->data.strconcat.right = right;
    return n;
}

AstNode *ast_keyword(const char *arg, AstNode *value) {
    AstNode *n = alloc_node(AST_KEYWORD);
    n->data.keyword.arg = dup_str(arg);
    n->data.keyword.value = value;
    return n;
}

AstNode *ast_kwarg(AstNode *value) {
    AstNode *n = alloc_node(AST_KWARG);
    n->data.starred.value = value;
    return n;
}

/* ========== Statement Constructors ========== */

AstNode *ast_expr_stmt(AstNode *value) {
    AstNode *n = alloc_node(AST_EXPR_STMT);
    n->data.expr_stmt.value = value;
    return n;
}

AstNode *ast_assign(AstNode *target, AstList *values) {
    AstNode *n = alloc_node(AST_ASSIGN);
    n->data.assign.target = target;
    n->data.assign.values = values ? values : ast_list_new();
    return n;
}

AstNode *ast_augassign(AstNode *target, Operator op, AstNode *value) {
    AstNode *n = alloc_node(AST_AUGASSIGN);
    n->data.augassign.target = target;
    n->data.augassign.op = op;
    n->data.augassign.value = value;
    return n;
}

AstNode *ast_annassign(AstNode *target, AstNode *annotation, AstNode *value) {
    AstNode *n = alloc_node(AST_ANNASSIGN);
    n->data.annassign.target = target;
    n->data.annassign.annotation = annotation;
    n->data.annassign.value = value;
    return n;
}

AstNode *ast_del(AstList *targets) {
    AstNode *n = alloc_node(AST_DEL);
    n->data.del.targets = targets ? targets : ast_list_new();
    return n;
}

AstNode *ast_pass(void) {
    return alloc_node(AST_PASS);
}

AstNode *ast_break(void) {
    return alloc_node(AST_BREAK);
}

AstNode *ast_continue(void) {
    return alloc_node(AST_CONTINUE);
}

AstNode *ast_return(AstNode *value) {
    AstNode *n = alloc_node(AST_RETURN);
    n->data.ret.value = value;
    return n;
}

AstNode *ast_raise(AstNode *exc, AstNode *cause) {
    AstNode *n = alloc_node(AST_RAISE);
    n->data.raise.exc = exc;
    n->data.raise.cause = cause;
    return n;
}

AstNode *ast_global(AstList *names) {
    AstNode *n = alloc_node(AST_GLOBAL);
    n->data.globalnonlocal.names = names ? names : ast_list_new();
    return n;
}

AstNode *ast_nonlocal(AstList *names) {
    AstNode *n = alloc_node(AST_NONLOCAL);
    n->data.globalnonlocal.names = names ? names : ast_list_new();
    return n;
}

AstNode *ast_assert(AstNode *test, AstNode *msg) {
    AstNode *n = alloc_node(AST_ASSERT);
    n->data.assert_stmt.test = test;
    n->data.assert_stmt.msg = msg;
    return n;
}

AstNode *ast_import(AstList *names) {
    AstNode *n = alloc_node(AST_IMPORT);
    n->data.import.names = names ? names : ast_list_new();
    return n;
}

AstNode *ast_importfrom(AstNode *module, AstList *names, int level) {
    AstNode *n = alloc_node(AST_IMPORTFROM);
    n->data.importfrom.module = module;
    n->data.importfrom.names = names;
    n->data.importfrom.level = level;
    return n;
}

AstNode *ast_alias(AstNode *name, const char *asname) {
    AstNode *n = alloc_node(AST_ALIAS);
    n->data.alias.name = name;
    n->data.alias.asname = dup_str(asname);
    return n;
}

/* ========== Compound Statement Constructors ========== */

AstNode *ast_if(AstNode *test, AstNode *body, AstList *elifs, AstNode *orelse) {
    AstNode *n = alloc_node(AST_IF);
    n->data.if_stmt.test = test;
    n->data.if_stmt.body = body;
    n->data.if_stmt.elifs = elifs;
    n->data.if_stmt.orelse = orelse;
    return n;
}

AstNode *ast_elif(AstNode *test, AstNode *body) {
    AstNode *n = alloc_node(AST_ELIF);
    n->data.elif.test = test;
    n->data.elif.body = body;
    return n;
}

AstNode *ast_while(AstNode *test, AstNode *body, AstNode *orelse) {
    AstNode *n = alloc_node(AST_WHILE);
    n->data.while_stmt.test = test;
    n->data.while_stmt.body = body;
    n->data.while_stmt.orelse = orelse;
    return n;
}

AstNode *ast_for(AstNode *target, AstNode *iter, AstNode *body, AstNode *orelse) {
    AstNode *n = alloc_node(AST_FOR);
    n->data.for_stmt.target = target;
    n->data.for_stmt.iter = iter;
    n->data.for_stmt.body = body;
    n->data.for_stmt.orelse = orelse;
    return n;
}

AstNode *ast_try(AstNode *body, AstList *handlers, AstNode *orelse, AstNode *finalbody) {
    AstNode *n = alloc_node(AST_TRY);
    n->data.try_stmt.body = body;
    n->data.try_stmt.handlers = handlers;
    n->data.try_stmt.orelse = orelse;
    n->data.try_stmt.finalbody = finalbody;
    return n;
}

AstNode *ast_except(AstNode *type, const char *name, AstNode *body) {
    AstNode *n = alloc_node(AST_EXCEPT);
    n->data.except.type = type;
    n->data.except.name = dup_str(name);
    n->data.except.body = body;
    return n;
}

AstNode *ast_with(AstList *items, AstNode *body) {
    AstNode *n = alloc_node(AST_WITH);
    n->data.with_stmt.items = items ? items : ast_list_new();
    n->data.with_stmt.body = body;
    return n;
}

AstNode *ast_withitem(AstNode *context, AstNode *var) {
    AstNode *n = alloc_node(AST_WITHITEM);
    n->data.withitem.context = context;
    n->data.withitem.var = var;
    return n;
}

AstNode *ast_funcdef(const char *name, AstList *params, AstNode *returns, AstNode *body) {
    AstNode *n = alloc_node(AST_FUNCDEF);
    n->data.funcdef.name = dup_str(name);
    n->data.funcdef.params = params ? params : ast_list_new();
    n->data.funcdef.returns = returns;
    n->data.funcdef.body = body;
    return n;
}

AstNode *ast_classdef(const char *name, AstList *bases, AstNode *body) {
    AstNode *n = alloc_node(AST_CLASSDEF);
    n->data.classdef.name = dup_str(name);
    n->data.classdef.bases = bases;
    n->data.classdef.body = body;
    return n;
}

AstNode *ast_decorated(AstList *decorators, AstNode *def) {
    AstNode *n = alloc_node(AST_DECORATED);
    n->data.decorated.decorators = decorators ? decorators : ast_list_new();
    n->data.decorated.def = def;
    return n;
}

AstNode *ast_async(AstNode *stmt) {
    AstNode *n = alloc_node(AST_ASYNC);
    n->data.async.stmt = stmt;
    return n;
}

/* ========== Parameter Constructors ========== */

AstNode *ast_param(const char *name, AstNode *annotation, AstNode *default_val) {
    AstNode *n = alloc_node(AST_PARAM);
    n->data.param.name = dup_str(name);
    n->data.param.annotation = annotation;
    n->data.param.default_val = default_val;
    n->data.param.is_star = 0;
    n->data.param.is_kwargs = 0;
    return n;
}

AstNode *ast_param_star(const char *name, AstNode *annotation) {
    AstNode *n = alloc_node(AST_PARAM_STAR);
    n->data.param.name = dup_str(name);
    n->data.param.annotation = annotation;
    n->data.param.default_val = NULL;
    n->data.param.is_star = 1;
    n->data.param.is_kwargs = 0;
    return n;
}

AstNode *ast_param_kwargs(const char *name, AstNode *annotation) {
    AstNode *n = alloc_node(AST_PARAM_KWARGS);
    n->data.param.name = dup_str(name);
    n->data.param.annotation = annotation;
    n->data.param.default_val = NULL;
    n->data.param.is_star = 0;
    n->data.param.is_kwargs = 1;
    return n;
}

/* ========== Comprehension Constructors ========== */

AstNode *ast_comprehension(AstNode *target, AstNode *iter, AstNode *next, int is_async) {
    AstNode *n = alloc_node(AST_COMPREHENSION);
    n->data.comprehension.target = target;
    n->data.comprehension.iter = iter;
    n->data.comprehension.next = next;
    n->data.comprehension.is_async = is_async;
    return n;
}

AstNode *ast_compif(AstNode *test, AstNode *next) {
    AstNode *n = alloc_node(AST_COMPIF);
    n->data.compif.test = test;
    n->data.compif.next = next;
    return n;
}

/* ========== Trailer Constructors ========== */

AstNode *ast_trailer_call(AstList *args) {
    AstNode *n = alloc_node(AST_TRAILER_CALL);
    n->data.trailer_call.args = args ? args : ast_list_new();
    return n;
}

AstNode *ast_trailer_subscript(AstList *slice) {
    AstNode *n = alloc_node(AST_TRAILER_SUBSCRIPT);
    n->data.trailer_subscript.slice = slice ? slice : ast_list_new();
    return n;
}

AstNode *ast_trailer_attr(const char *attr) {
    AstNode *n = alloc_node(AST_TRAILER_ATTR);
    n->data.trailer_attr.attr = dup_str(attr);
    return n;
}

/* ========== Module/Stmtlist ========== */

AstNode *ast_module(AstList *body) {
    AstNode *n = alloc_node(AST_MODULE);
    n->data.module.body = body ? body : ast_list_new();
    return n;
}

AstNode *ast_stmtlist(AstList *stmts) {
    AstNode *n = alloc_node(AST_STMTLIST);
    n->data.module.body = stmts ? stmts : ast_list_new();
    return n;
}

/* ========== Debug ========== */

const char *ast_kind_name(AstKind kind) {
    static const char *names[] = {
        "INT", "FLOAT", "STRING", "BOOL", "NONE", "ELLIPSIS",
        "NAME", "BINOP", "UNARYOP", "COMPARE", "BOOLOP",
        "CALL", "SUBSCRIPT", "ATTRIBUTE", "SLICE",
        "LIST", "TUPLE", "DICT", "SET",
        "LISTCOMP", "DICTCOMP", "SETCOMP", "GENEXP",
        "LAMBDA", "IFEXP", "STARRED", "AWAIT", "YIELD", "YIELDFROM",
        "NAMEDEXPR", "STRCONCAT", "KEYWORD", "KWARG",
        "EXPR_STMT", "ASSIGN", "AUGASSIGN", "ANNASSIGN",
        "DEL", "PASS", "BREAK", "CONTINUE",
        "RETURN", "RAISE", "GLOBAL", "NONLOCAL", "ASSERT",
        "IMPORT", "IMPORTFROM", "ALIAS",
        "IF", "ELIF", "WHILE", "FOR", "TRY", "EXCEPT", "WITH", "WITHITEM",
        "FUNCDEF", "CLASSDEF", "DECORATED", "ASYNC",
        "PARAM", "PARAM_STAR", "PARAM_KWARGS",
        "COMPREHENSION", "COMPIF",
        "TRAILER_CALL", "TRAILER_SUBSCRIPT", "TRAILER_ATTR",
        "MODULE", "STMTLIST"
    };
    if (kind >= 0 && kind < (int)(sizeof(names)/sizeof(names[0])))
        return names[kind];
    return "UNKNOWN";
}

const char *op_name(Operator op) {
    static const char *names[] = {
        "+", "-", "*", "/", "%", "**", "//", "@",
        "<<", ">>", "|", "^", "&",
        "and", "or",
        "not", "+", "-", "~",
        "==", "!=", "<", "<=", ">", ">=", "is", "is not", "in", "not in"
    };
    if (op >= 0 && op < (int)(sizeof(names)/sizeof(names[0])))
        return names[op];
    return "?";
}

static void print_indent(int indent) {
    for (int i = 0; i < indent; i++) printf("  ");
}

static void print_list(AstList *list, int indent) {
    if (!list || list->count == 0) return;
    for (int i = 0; i < list->count; i++) {
        ast_print(list->items[i], indent);
    }
}

void ast_print(AstNode *node, int indent) {
    if (!node) return;
    print_indent(indent);
    printf("%s", ast_kind_name(node->kind));
    switch (node->kind) {
    case AST_INT: printf(": %d\n", node->data.int_val); break;
    case AST_FLOAT: printf(": %g\n", node->data.float_val); break;
    case AST_STRING: printf(": %s\n", node->data.str_val ? node->data.str_val : ""); break;
    case AST_BOOL: printf(": %s\n", node->data.bool_val ? "True" : "False"); break;
    case AST_NONE: printf("\n"); break;
    case AST_ELLIPSIS: printf("\n"); break;
    case AST_NAME: printf(": %s\n", node->data.name.id ? node->data.name.id : ""); break;
    case AST_BINOP:
        printf(": %s\n", op_name(node->data.binop.op));
        ast_print(node->data.binop.left, indent + 1);
        ast_print(node->data.binop.right, indent + 1);
        break;
    case AST_UNARYOP:
        printf(": %s\n", op_name(node->data.unaryop.op));
        ast_print(node->data.unaryop.operand, indent + 1);
        break;
    case AST_COMPARE:
        printf(": %s\n", op_name(node->data.compare.op));
        ast_print(node->data.compare.left, indent + 1);
        ast_print(node->data.compare.right, indent + 1);
        break;
    case AST_BOOLOP:
        printf(": %s\n", op_name(node->data.boolop.op));
        ast_print(node->data.boolop.left, indent + 1);
        ast_print(node->data.boolop.right, indent + 1);
        break;
    case AST_CALL:
        printf("\n");
        print_indent(indent + 1); printf("func:\n");
        ast_print(node->data.call.func, indent + 2);
        if (node->data.call.args && node->data.call.args->count > 0) {
            print_indent(indent + 1); printf("args:\n");
            print_list(node->data.call.args, indent + 2);
        }
        break;
    case AST_ATTRIBUTE:
        printf(": .%s\n", node->data.attribute.attr ? node->data.attribute.attr : "");
        ast_print(node->data.attribute.value, indent + 1);
        break;
    case AST_SUBSCRIPT:
        printf("\n");
        ast_print(node->data.subscript.value, indent + 1);
        print_indent(indent + 1); printf("slice:\n");
        ast_print(node->data.subscript.slice, indent + 2);
        break;
    case AST_SLICE:
        printf("\n");
        if (node->data.slice.lower) { print_indent(indent + 1); printf("lower:\n"); ast_print(node->data.slice.lower, indent + 2); }
        if (node->data.slice.upper) { print_indent(indent + 1); printf("upper:\n"); ast_print(node->data.slice.upper, indent + 2); }
        if (node->data.slice.step) { print_indent(indent + 1); printf("step:\n"); ast_print(node->data.slice.step, indent + 2); }
        break;
    case AST_LIST:
    case AST_TUPLE:
    case AST_SET:
        printf("\n");
        print_list(node->data.list.elts, indent + 1);
        break;
    case AST_DICT:
        printf("\n");
        if (node->data.dict.keys) {
            for (int i = 0; i < node->data.dict.keys->count; i++) {
                print_indent(indent + 1); printf("key:\n");
                ast_print(node->data.dict.keys->items[i], indent + 2);
                print_indent(indent + 1); printf("value:\n");
                ast_print(node->data.dict.values->items[i], indent + 2);
            }
        }
        break;
    case AST_EXPR_STMT:
        printf("\n");
        ast_print(node->data.expr_stmt.value, indent + 1);
        break;
    case AST_ASSIGN:
        printf("\n");
        print_indent(indent + 1); printf("target:\n");
        ast_print(node->data.assign.target, indent + 2);
        print_indent(indent + 1); printf("value:\n");
        if (node->data.assign.values && node->data.assign.values->count > 0) {
            ast_print(node->data.assign.values->items[node->data.assign.values->count - 1], indent + 2);
        }
        break;
    case AST_AUGASSIGN:
        printf(": %s=\n", op_name(node->data.augassign.op));
        print_indent(indent + 1); printf("target:\n");
        ast_print(node->data.augassign.target, indent + 2);
        print_indent(indent + 1); printf("value:\n");
        ast_print(node->data.augassign.value, indent + 2);
        break;
    case AST_RETURN:
        printf("\n");
        if (node->data.ret.value) ast_print(node->data.ret.value, indent + 1);
        break;
    case AST_IF:
        printf("\n");
        print_indent(indent + 1); printf("test:\n");
        ast_print(node->data.if_stmt.test, indent + 2);
        print_indent(indent + 1); printf("body:\n");
        ast_print(node->data.if_stmt.body, indent + 2);
        if (node->data.if_stmt.orelse) {
            print_indent(indent + 1); printf("else:\n");
            ast_print(node->data.if_stmt.orelse, indent + 2);
        }
        break;
    case AST_WHILE:
        printf("\n");
        print_indent(indent + 1); printf("test:\n");
        ast_print(node->data.while_stmt.test, indent + 2);
        print_indent(indent + 1); printf("body:\n");
        ast_print(node->data.while_stmt.body, indent + 2);
        break;
    case AST_FOR:
        printf("\n");
        print_indent(indent + 1); printf("target:\n");
        ast_print(node->data.for_stmt.target, indent + 2);
        print_indent(indent + 1); printf("iter:\n");
        ast_print(node->data.for_stmt.iter, indent + 2);
        print_indent(indent + 1); printf("body:\n");
        ast_print(node->data.for_stmt.body, indent + 2);
        break;
    case AST_FUNCDEF:
        printf(": %s\n", node->data.funcdef.name ? node->data.funcdef.name : "");
        if (node->data.funcdef.params && node->data.funcdef.params->count > 0) {
            print_indent(indent + 1); printf("params:\n");
            print_list(node->data.funcdef.params, indent + 2);
        }
        print_indent(indent + 1); printf("body:\n");
        ast_print(node->data.funcdef.body, indent + 2);
        break;
    case AST_CLASSDEF:
        printf(": %s\n", node->data.classdef.name ? node->data.classdef.name : "");
        if (node->data.classdef.bases && node->data.classdef.bases->count > 0) {
            print_indent(indent + 1); printf("bases:\n");
            print_list(node->data.classdef.bases, indent + 2);
        }
        print_indent(indent + 1); printf("body:\n");
        ast_print(node->data.classdef.body, indent + 2);
        break;
    case AST_PARAM:
    case AST_PARAM_STAR:
    case AST_PARAM_KWARGS:
        printf(": %s%s%s\n",
               node->data.param.is_kwargs ? "**" : (node->data.param.is_star ? "*" : ""),
               node->data.param.name ? node->data.param.name : "",
               node->data.param.default_val ? " (has default)" : "");
        break;
    case AST_LAMBDA:
        printf("\n");
        if (node->data.lambda.params && node->data.lambda.params->count > 0) {
            print_indent(indent + 1); printf("params:\n");
            print_list(node->data.lambda.params, indent + 2);
        }
        print_indent(indent + 1); printf("body:\n");
        ast_print(node->data.lambda.body, indent + 2);
        break;
    case AST_PASS:
    case AST_BREAK:
    case AST_CONTINUE:
        printf("\n");
        break;
    case AST_MODULE:
    case AST_STMTLIST:
        printf("\n");
        print_list(node->data.module.body, indent + 1);
        break;
    case AST_STRCONCAT:
        printf("\n");
        ast_print(node->data.strconcat.left, indent + 1);
        ast_print(node->data.strconcat.right, indent + 1);
        break;
    case AST_IMPORTFROM:
        printf(": level=%d\n", node->data.importfrom.level);
        if (node->data.importfrom.module) {
            print_indent(indent + 1); printf("module:\n");
            ast_print(node->data.importfrom.module, indent + 2);
        }
        if (node->data.importfrom.names && node->data.importfrom.names->count > 0) {
            print_indent(indent + 1); printf("names:\n");
            print_list(node->data.importfrom.names, indent + 2);
        }
        break;
    default:
        printf("\n");
        break;
    }
}
