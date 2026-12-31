/*
 * ast.c - Python 3.12 AST implementation, arena cleanup, and printers
 */

#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include "ast.h"

/* ========== Arena Allocator ========== */

#define ARENA_SLAB_SIZE (64 * 1024)

typedef struct ArenaSlab {
    struct ArenaSlab *next;
    size_t used;
    size_t cap;
    char data[1];
} ArenaSlab;

static ArenaSlab *arena_head = NULL;
static AstList *all_lists = NULL;

static void *arena_alloc(size_t size) {
    size_t aligned = (size + 7u) & ~7u;
    if (!arena_head || arena_head->used + aligned > arena_head->cap) {
        size_t cap = aligned > ARENA_SLAB_SIZE ? aligned : ARENA_SLAB_SIZE;
        ArenaSlab *slab = (ArenaSlab *)malloc(sizeof(ArenaSlab) + cap);
        if (!slab) {
            fprintf(stderr, "Out of memory\n");
            exit(1);
        }
        slab->next = arena_head;
        slab->used = 0;
        slab->cap = cap;
        arena_head = slab;
    }
    void *ptr = arena_head->data + arena_head->used;
    arena_head->used += aligned;
    memset(ptr, 0, aligned);
    return ptr;
}

char *ast_strdup(const char *s) {
    if (!s)
        return NULL;
    size_t len = strlen(s) + 1;
    char *copy = (char *)arena_alloc(len);
    memcpy(copy, s, len);
    return copy;
}

void ast_free_all(void) {
    for (AstList *l = all_lists; l != NULL; l = l->next_alloc) {
        free(l->items);
        l->items = NULL;
    }
    all_lists = NULL;

    ArenaSlab *slab = arena_head;
    while (slab) {
        ArenaSlab *next = slab->next;
        free(slab);
        slab = next;
    }
    arena_head = NULL;
}

void ast_free(AstNode *node) {
    (void)node;
    ast_free_all();
}

/* ========== Allocation Helpers ========== */

static AstNode *alloc_node(AstKind kind) {
    AstNode *n = (AstNode *)arena_alloc(sizeof(AstNode));
    n->kind = kind;
    n->lineno = lex_lineno;
    return n;
}

static char *dup_str(const char *s) {
    return ast_strdup(s);
}

/* ========== List Functions ========== */

AstList *ast_list_new(void) {
    AstList *l = (AstList *)arena_alloc(sizeof(AstList));
    l->next_alloc = all_lists;
    all_lists = l;
    return l;
}

void ast_list_append(AstList *list, AstNode *node) {
    if (!list)
        return;
    if (list->count >= list->capacity) {
        int new_cap = list->capacity ? list->capacity * 2 : 4;
        AstNode **items = (AstNode **)realloc(
            list->items, (size_t)new_cap * sizeof(AstNode *));
        if (!items) {
            fprintf(stderr, "Out of memory\n");
            exit(1);
        }
        list->items = items;
        list->capacity = new_cap;
    }
    list->items[list->count++] = node;
}

void ast_list_prepend(AstList *list, AstNode *node) {
    if (!list)
        return;
    ast_list_append(list, NULL);
    for (int i = list->count - 1; i > 0; i--)
        list->items[i] = list->items[i - 1];
    list->items[0] = node;
}

AstList *ast_list_single(AstNode *node) {
    AstList *l = ast_list_new();
    ast_list_append(l, node);
    return l;
}

void ast_list_free(AstList *list) {
    (void)list;
}

/* ========== Helper Functions ========== */

/* Apply trailers (calls, subscripts, attributes) to an atom expression. */
AstNode *ast_apply_trailers(AstNode *atom, AstList *trailers) {
    AstNode *result = atom;
    if (!trailers)
        return result;
    for (int i = 0; i < trailers->count; i++) {
        AstNode *t = trailers->items[i];
        switch (t->kind) {
        case AST_TRAILER_CALL:
            result = ast_call(result, t->data.trailer_call.args);
            break;
        case AST_TRAILER_SUBSCRIPT: {
            AstList *sl = t->data.trailer_subscript.slice;
            AstNode *idx = (sl && sl->count == 1)
                ? sl->items[0] : ast_tuple(sl);
            result = ast_subscript(result, idx);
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

AstNode *ast_int(unsigned long long value) {
    AstNode *n = alloc_node(AST_INT);
    n->data.int_val = value;
    return n;
}

AstNode *ast_float(double value) {
    AstNode *n = alloc_node(AST_FLOAT);
    n->data.float_val = value;
    return n;
}

AstNode *ast_complex(double imag) {
    AstNode *n = alloc_node(AST_COMPLEX);
    n->data.float_val = imag;
    return n;
}

AstNode *ast_string(const char *value) {
    AstNode *n = alloc_node(AST_STRING);
    n->data.str_val = dup_str(value);
    return n;
}

AstNode *ast_bool(int value) {
    AstNode *n = alloc_node(AST_BOOL);
    n->data.bool_val = value ? 1 : 0;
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

AstNode *ast_compare_new(AstNode *left, Operator op, AstNode *right) {
    AstNode *n = alloc_node(AST_COMPARE);
    n->data.compare.left = left;
    n->data.compare.comparators = ast_list_single(right);
    n->data.compare.op_cap = 4;
    n->data.compare.ops = (Operator *)arena_alloc(
        (size_t)n->data.compare.op_cap * sizeof(Operator));
    n->data.compare.ops[0] = op;
    n->data.compare.op_count = 1;
    return n;
}

AstNode *ast_compare_append(AstNode *cmp, Operator op, AstNode *right) {
    if (!cmp || cmp->kind != AST_COMPARE)
        return ast_compare_new(cmp, op, right);
    if (cmp->data.compare.op_count >= cmp->data.compare.op_cap) {
        int new_cap = cmp->data.compare.op_cap * 2;
        Operator *ops = (Operator *)arena_alloc(
            (size_t)new_cap * sizeof(Operator));
        memcpy(ops, cmp->data.compare.ops,
               (size_t)cmp->data.compare.op_count * sizeof(Operator));
        cmp->data.compare.ops = ops;
        cmp->data.compare.op_cap = new_cap;
    }
    cmp->data.compare.ops[cmp->data.compare.op_count++] = op;
    ast_list_append(cmp->data.compare.comparators, right);
    return cmp;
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

AstNode *ast_assign(AstList *targets, AstNode *value) {
    AstNode *n = alloc_node(AST_ASSIGN);
    n->data.assign.targets = targets ? targets : ast_list_new();
    n->data.assign.value = value;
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

AstNode *ast_pass(void) { return alloc_node(AST_PASS); }
AstNode *ast_break(void) { return alloc_node(AST_BREAK); }
AstNode *ast_continue(void) { return alloc_node(AST_CONTINUE); }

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

AstNode *ast_for(AstNode *target, AstNode *iter,
                 AstNode *body, AstNode *orelse) {
    AstNode *n = alloc_node(AST_FOR);
    n->data.for_stmt.target = target;
    n->data.for_stmt.iter = iter;
    n->data.for_stmt.body = body;
    n->data.for_stmt.orelse = orelse;
    return n;
}

AstNode *ast_try(AstNode *body, AstList *handlers,
                 AstNode *orelse, AstNode *finalbody) {
    AstNode *n = alloc_node(AST_TRY);
    n->data.try_stmt.body = body;
    n->data.try_stmt.handlers = handlers;
    n->data.try_stmt.orelse = orelse;
    n->data.try_stmt.finalbody = finalbody;
    return n;
}

AstNode *ast_try_star(AstNode *body, AstList *handlers,
                      AstNode *orelse, AstNode *finalbody) {
    AstNode *n = alloc_node(AST_TRY_STAR);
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

AstNode *ast_funcdef(const char *name, AstList *type_params, AstList *params,
                     AstNode *returns, AstNode *body) {
    AstNode *n = alloc_node(AST_FUNCDEF);
    n->data.funcdef.name = dup_str(name);
    n->data.funcdef.type_params = type_params;
    n->data.funcdef.params = params ? params : ast_list_new();
    n->data.funcdef.returns = returns;
    n->data.funcdef.body = body;
    return n;
}

AstNode *ast_classdef(const char *name, AstList *type_params,
                      AstList *bases, AstNode *body) {
    AstNode *n = alloc_node(AST_CLASSDEF);
    n->data.classdef.name = dup_str(name);
    n->data.classdef.type_params = type_params;
    n->data.classdef.bases = bases;
    n->data.classdef.body = body;
    return n;
}

AstNode *ast_joinedstr(AstList *values) {
    AstNode *n = alloc_node(AST_JOINEDSTR);
    n->data.joinedstr.values = values ? values : ast_list_new();
    return n;
}

AstNode *ast_formattedvalue(AstNode *value, char conversion,
                            int debug_eq, AstNode *format_spec) {
    AstNode *n = alloc_node(AST_FORMATTEDVALUE);
    n->data.formattedvalue.value = value;
    n->data.formattedvalue.conversion = conversion;
    n->data.formattedvalue.debug_eq = debug_eq;
    n->data.formattedvalue.format_spec = format_spec;
    return n;
}

AstNode *ast_typealias(const char *name, AstList *type_params, AstNode *value) {
    AstNode *n = alloc_node(AST_TYPEALIAS);
    n->data.typealias.name = dup_str(name);
    n->data.typealias.type_params = type_params;
    n->data.typealias.value = value;
    return n;
}

AstNode *ast_typevar(const char *name, AstNode *bound) {
    AstNode *n = alloc_node(AST_TYPEVAR);
    n->data.typeparam.name = dup_str(name);
    n->data.typeparam.bound = bound;
    return n;
}

AstNode *ast_typevartuple(const char *name) {
    AstNode *n = alloc_node(AST_TYPEVARTUPLE);
    n->data.typeparam.name = dup_str(name);
    return n;
}

AstNode *ast_paramspec(const char *name) {
    AstNode *n = alloc_node(AST_PARAMSPEC);
    n->data.typeparam.name = dup_str(name);
    return n;
}

AstNode *ast_match(AstNode *subject, AstList *cases) {
    AstNode *n = alloc_node(AST_MATCH);
    n->data.match_stmt.subject = subject;
    n->data.match_stmt.cases = cases ? cases : ast_list_new();
    return n;
}

AstNode *ast_match_case(AstNode *pattern, AstNode *guard, AstNode *body) {
    AstNode *n = alloc_node(AST_MATCH_CASE);
    n->data.match_case.pattern = pattern;
    n->data.match_case.guard = guard;
    n->data.match_case.body = body;
    return n;
}

AstNode *ast_match_value(AstNode *value) {
    AstNode *n = alloc_node(AST_MATCH_VALUE);
    n->data.expr_stmt.value = value;
    return n;
}

AstNode *ast_match_singleton(AstNode *value) {
    AstNode *n = alloc_node(AST_MATCH_SINGLETON);
    n->data.expr_stmt.value = value;
    return n;
}

AstNode *ast_match_sequence(AstList *patterns) {
    AstNode *n = alloc_node(AST_MATCH_SEQUENCE);
    n->data.list.elts = patterns ? patterns : ast_list_new();
    return n;
}

AstNode *ast_match_mapping(AstList *keys, AstList *patterns, const char *rest) {
    AstNode *n = alloc_node(AST_MATCH_MAPPING);
    n->data.match_mapping.keys = keys ? keys : ast_list_new();
    n->data.match_mapping.patterns = patterns ? patterns : ast_list_new();
    n->data.match_mapping.rest = dup_str(rest);
    return n;
}

AstNode *ast_match_class(AstNode *cls, AstList *patterns,
                         AstList *kwd_attrs, AstList *kwd_patterns) {
    AstNode *n = alloc_node(AST_MATCH_CLASS);
    n->data.match_class.cls = cls;
    n->data.match_class.patterns = patterns;
    n->data.match_class.kwd_attrs = kwd_attrs;
    n->data.match_class.kwd_patterns = kwd_patterns;
    return n;
}

AstNode *ast_match_star(const char *name) {
    AstNode *n = alloc_node(AST_MATCH_STAR);
    n->data.name.id = dup_str(name);
    return n;
}

AstNode *ast_match_as(AstNode *pattern, const char *name) {
    AstNode *n = alloc_node(AST_MATCH_AS);
    n->data.match_as.pattern = pattern;
    n->data.match_as.name = dup_str(name);
    return n;
}

AstNode *ast_match_or(AstList *patterns) {
    AstNode *n = alloc_node(AST_MATCH_OR);
    n->data.list.elts = patterns ? patterns : ast_list_new();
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

/* ========== Parameter & Comprehension Constructors ========== */

AstNode *ast_param(const char *name, AstNode *annotation,
                   AstNode *default_val) {
    AstNode *n = alloc_node(AST_PARAM);
    n->data.param.name = dup_str(name);
    n->data.param.annotation = annotation;
    n->data.param.default_val = default_val;
    return n;
}

AstNode *ast_param_star(const char *name, AstNode *annotation) {
    AstNode *n = alloc_node(AST_PARAM_STAR);
    n->data.param.name = dup_str(name);
    n->data.param.annotation = annotation;
    n->data.param.is_star = 1;
    return n;
}

AstNode *ast_param_kwargs(const char *name, AstNode *annotation) {
    AstNode *n = alloc_node(AST_PARAM_KWARGS);
    n->data.param.name = dup_str(name);
    n->data.param.annotation = annotation;
    n->data.param.is_kwargs = 1;
    return n;
}

AstNode *ast_param_posonly(void) {
    return alloc_node(AST_PARAM_POSONLY);
}

AstNode *ast_comprehension(AstNode *target, AstNode *iter,
                           AstNode *next, int is_async) {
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

/* ========== Name Tables ========== */

const char *ast_kind_name(AstKind kind) {
    switch (kind) {
    case AST_INT:               return "INT";
    case AST_FLOAT:             return "FLOAT";
    case AST_COMPLEX:           return "COMPLEX";
    case AST_STRING:            return "STRING";
    case AST_BOOL:              return "BOOL";
    case AST_NONE:              return "NONE";
    case AST_ELLIPSIS:          return "ELLIPSIS";
    case AST_NAME:              return "NAME";
    case AST_BINOP:             return "BINOP";
    case AST_UNARYOP:           return "UNARYOP";
    case AST_COMPARE:           return "COMPARE";
    case AST_BOOLOP:            return "BOOLOP";
    case AST_CALL:              return "CALL";
    case AST_SUBSCRIPT:         return "SUBSCRIPT";
    case AST_ATTRIBUTE:         return "ATTRIBUTE";
    case AST_SLICE:             return "SLICE";
    case AST_LIST:              return "LIST";
    case AST_TUPLE:             return "TUPLE";
    case AST_DICT:              return "DICT";
    case AST_SET:               return "SET";
    case AST_LISTCOMP:          return "LISTCOMP";
    case AST_DICTCOMP:          return "DICTCOMP";
    case AST_SETCOMP:           return "SETCOMP";
    case AST_GENEXP:            return "GENEXP";
    case AST_LAMBDA:            return "LAMBDA";
    case AST_IFEXP:             return "IFEXP";
    case AST_STARRED:           return "STARRED";
    case AST_AWAIT:             return "AWAIT";
    case AST_YIELD:             return "YIELD";
    case AST_YIELDFROM:         return "YIELDFROM";
    case AST_NAMEDEXPR:         return "NAMEDEXPR";
    case AST_STRCONCAT:         return "STRCONCAT";
    case AST_KEYWORD:           return "KEYWORD";
    case AST_KWARG:             return "KWARG";
    case AST_JOINEDSTR:         return "JOINEDSTR";
    case AST_FORMATTEDVALUE:    return "FORMATTEDVALUE";
    case AST_EXPR_STMT:         return "EXPR_STMT";
    case AST_ASSIGN:            return "ASSIGN";
    case AST_AUGASSIGN:         return "AUGASSIGN";
    case AST_ANNASSIGN:         return "ANNASSIGN";
    case AST_DEL:               return "DEL";
    case AST_PASS:              return "PASS";
    case AST_BREAK:             return "BREAK";
    case AST_CONTINUE:          return "CONTINUE";
    case AST_RETURN:            return "RETURN";
    case AST_RAISE:             return "RAISE";
    case AST_GLOBAL:            return "GLOBAL";
    case AST_NONLOCAL:          return "NONLOCAL";
    case AST_ASSERT:            return "ASSERT";
    case AST_IMPORT:            return "IMPORT";
    case AST_IMPORTFROM:        return "IMPORTFROM";
    case AST_ALIAS:             return "ALIAS";
    case AST_IF:                return "IF";
    case AST_ELIF:              return "ELIF";
    case AST_WHILE:             return "WHILE";
    case AST_FOR:               return "FOR";
    case AST_TRY:               return "TRY";
    case AST_TRY_STAR:          return "TRY_STAR";
    case AST_EXCEPT:            return "EXCEPT";
    case AST_WITH:              return "WITH";
    case AST_WITHITEM:          return "WITHITEM";
    case AST_FUNCDEF:           return "FUNCDEF";
    case AST_CLASSDEF:          return "CLASSDEF";
    case AST_DECORATED:         return "DECORATED";
    case AST_ASYNC:             return "ASYNC";
    case AST_PARAM:             return "PARAM";
    case AST_PARAM_STAR:        return "PARAM_STAR";
    case AST_PARAM_KWARGS:      return "PARAM_KWARGS";
    case AST_PARAM_POSONLY:     return "PARAM_POSONLY";
    case AST_TYPEALIAS:         return "TYPEALIAS";
    case AST_TYPEVAR:           return "TYPEVAR";
    case AST_TYPEVARTUPLE:      return "TYPEVARTUPLE";
    case AST_PARAMSPEC:         return "PARAMSPEC";
    case AST_MATCH:             return "MATCH";
    case AST_MATCH_CASE:        return "MATCH_CASE";
    case AST_MATCH_VALUE:       return "MATCH_VALUE";
    case AST_MATCH_SINGLETON:   return "MATCH_SINGLETON";
    case AST_MATCH_SEQUENCE:    return "MATCH_SEQUENCE";
    case AST_MATCH_MAPPING:     return "MATCH_MAPPING";
    case AST_MATCH_CLASS:       return "MATCH_CLASS";
    case AST_MATCH_STAR:        return "MATCH_STAR";
    case AST_MATCH_AS:          return "MATCH_AS";
    case AST_MATCH_OR:          return "MATCH_OR";
    case AST_COMPREHENSION:     return "COMPREHENSION";
    case AST_COMPIF:            return "COMPIF";
    case AST_TRAILER_CALL:      return "TRAILER_CALL";
    case AST_TRAILER_SUBSCRIPT: return "TRAILER_SUBSCRIPT";
    case AST_TRAILER_ATTR:      return "TRAILER_ATTR";
    case AST_MODULE:            return "MODULE";
    case AST_STMTLIST:          return "STMTLIST";
    }
    return "UNKNOWN";
}

const char *op_name(Operator op) {
    switch (op) {
    case OP_ADD:      return "+";
    case OP_SUB:      return "-";
    case OP_MUL:      return "*";
    case OP_DIV:      return "/";
    case OP_MOD:      return "%";
    case OP_POW:      return "**";
    case OP_FLOORDIV: return "//";
    case OP_MATMUL:   return "@";
    case OP_LSHIFT:   return "<<";
    case OP_RSHIFT:   return ">>";
    case OP_BITOR:    return "|";
    case OP_BITXOR:   return "^";
    case OP_BITAND:   return "&";
    case OP_AND:      return "and";
    case OP_OR:       return "or";
    case OP_NOT:      return "not";
    case OP_UADD:     return "+";
    case OP_USUB:     return "-";
    case OP_INVERT:   return "~";
    case OP_EQ:       return "==";
    case OP_NE:       return "!=";
    case OP_LT:       return "<";
    case OP_LE:       return "<=";
    case OP_GT:       return ">";
    case OP_GE:       return ">=";
    case OP_IS:       return "is";
    case OP_ISNOT:    return "is not";
    case OP_IN:       return "in";
    case OP_NOTIN:    return "not in";
    }
    return "?";
}

/* ========== ASCII Tree Printer ========== */

static void print_indent(int indent) {
    for (int i = 0; i < indent; i++)
        printf("  ");
}

static void print_list(AstList *list, int indent) {
    if (!list)
        return;
    for (int i = 0; i < list->count; i++)
        ast_print(list->items[i], indent);
}

void ast_print(AstNode *node, int indent) {
    if (!node)
        return;
    print_indent(indent);
    printf("%s", ast_kind_name(node->kind));

    switch (node->kind) {
    case AST_INT:
        printf(": %llu\n", node->data.int_val);
        break;
    case AST_FLOAT:
        printf(": %g\n", node->data.float_val);
        break;
    case AST_COMPLEX:
        printf(": %gj\n", node->data.float_val);
        break;
    case AST_STRING:
        printf(": %s\n", node->data.str_val ? node->data.str_val : "");
        break;
    case AST_BOOL:
        printf(": %s\n", node->data.bool_val ? "True" : "False");
        break;
    case AST_NONE:
    case AST_ELLIPSIS:
    case AST_PASS:
    case AST_BREAK:
    case AST_CONTINUE:
    case AST_PARAM_POSONLY:
        printf("\n");
        break;
    case AST_NAME:
        printf(": %s\n", node->data.name.id ? node->data.name.id : "");
        break;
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
        printf(":");
        for (int i = 0; i < node->data.compare.op_count; i++)
            printf(" %s", op_name(node->data.compare.ops[i]));
        printf("\n");
        ast_print(node->data.compare.left, indent + 1);
        print_list(node->data.compare.comparators, indent + 1);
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
    case AST_SUBSCRIPT:
        printf("\n");
        ast_print(node->data.subscript.value, indent + 1);
        print_indent(indent + 1); printf("slice:\n");
        ast_print(node->data.subscript.slice, indent + 2);
        break;
    case AST_ATTRIBUTE:
        printf(": .%s\n",
               node->data.attribute.attr ? node->data.attribute.attr : "");
        ast_print(node->data.attribute.value, indent + 1);
        break;
    case AST_SLICE:
        printf("\n");
        if (node->data.slice.lower) {
            print_indent(indent + 1); printf("lower:\n");
            ast_print(node->data.slice.lower, indent + 2);
        }
        if (node->data.slice.upper) {
            print_indent(indent + 1); printf("upper:\n");
            ast_print(node->data.slice.upper, indent + 2);
        }
        if (node->data.slice.step) {
            print_indent(indent + 1); printf("step:\n");
            ast_print(node->data.slice.step, indent + 2);
        }
        break;
    case AST_LIST:
    case AST_TUPLE:
    case AST_SET:
        printf("\n");
        print_list(node->data.list.elts, indent + 1);
        break;
    case AST_DICT:
        printf("\n");
        for (int i = 0; i < node->data.dict.keys->count; i++) {
            if (node->data.dict.keys->items[i]) {
                print_indent(indent + 1); printf("key:\n");
                ast_print(node->data.dict.keys->items[i], indent + 2);
                print_indent(indent + 1); printf("val:\n");
                ast_print(node->data.dict.values->items[i], indent + 2);
            } else {
                print_indent(indent + 1); printf("unpack:\n");
                ast_print(node->data.dict.values->items[i], indent + 2);
            }
        }
        break;
    case AST_LISTCOMP:
    case AST_SETCOMP:
    case AST_GENEXP:
        printf("\n");
        print_indent(indent + 1); printf("elt:\n");
        ast_print(node->data.comp.elt, indent + 2);
        print_indent(indent + 1); printf("comp:\n");
        ast_print(node->data.comp.comp, indent + 2);
        break;
    case AST_DICTCOMP:
        printf("\n");
        print_indent(indent + 1); printf("key:\n");
        ast_print(node->data.dictcomp.key, indent + 2);
        print_indent(indent + 1); printf("val:\n");
        ast_print(node->data.dictcomp.value, indent + 2);
        print_indent(indent + 1); printf("comp:\n");
        ast_print(node->data.dictcomp.comp, indent + 2);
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
    case AST_IFEXP:
        printf("\n");
        print_indent(indent + 1); printf("test:\n");
        ast_print(node->data.ifexp.test, indent + 2);
        print_indent(indent + 1); printf("body:\n");
        ast_print(node->data.ifexp.body, indent + 2);
        print_indent(indent + 1); printf("orelse:\n");
        ast_print(node->data.ifexp.orelse, indent + 2);
        break;
    case AST_STARRED:
    case AST_KWARG:
        printf("\n");
        ast_print(node->data.starred.value, indent + 1);
        break;
    case AST_AWAIT:
    case AST_YIELD:
    case AST_YIELDFROM:
        printf("\n");
        if (node->data.awaityield.value)
            ast_print(node->data.awaityield.value, indent + 1);
        break;
    case AST_NAMEDEXPR:
        printf("\n");
        print_indent(indent + 1); printf("target:\n");
        ast_print(node->data.namedexpr.target, indent + 2);
        print_indent(indent + 1); printf("value:\n");
        ast_print(node->data.namedexpr.value, indent + 2);
        break;
    case AST_STRCONCAT:
        printf("\n");
        ast_print(node->data.strconcat.left, indent + 1);
        ast_print(node->data.strconcat.right, indent + 1);
        break;
    case AST_KEYWORD:
        printf(": %s\n", node->data.keyword.arg ? node->data.keyword.arg : "");
        ast_print(node->data.keyword.value, indent + 1);
        break;
    case AST_JOINEDSTR:
        printf("\n");
        print_list(node->data.joinedstr.values, indent + 1);
        break;
    case AST_FORMATTEDVALUE:
        if (node->data.formattedvalue.debug_eq)
            printf(" (=)");
        if (node->data.formattedvalue.conversion)
            printf(" !%c", node->data.formattedvalue.conversion);
        printf("\n");
        ast_print(node->data.formattedvalue.value, indent + 1);
        if (node->data.formattedvalue.format_spec) {
            print_indent(indent + 1); printf("spec:\n");
            ast_print(node->data.formattedvalue.format_spec, indent + 2);
        }
        break;
    case AST_EXPR_STMT:
        printf("\n");
        ast_print(node->data.expr_stmt.value, indent + 1);
        break;
    case AST_ASSIGN:
        printf("\n");
        print_indent(indent + 1); printf("targets:\n");
        print_list(node->data.assign.targets, indent + 2);
        print_indent(indent + 1); printf("value:\n");
        ast_print(node->data.assign.value, indent + 2);
        break;
    case AST_AUGASSIGN:
        printf(": %s=\n", op_name(node->data.augassign.op));
        ast_print(node->data.augassign.target, indent + 1);
        ast_print(node->data.augassign.value, indent + 1);
        break;
    case AST_ANNASSIGN:
        printf("\n");
        print_indent(indent + 1); printf("target:\n");
        ast_print(node->data.annassign.target, indent + 2);
        print_indent(indent + 1); printf("annotation:\n");
        ast_print(node->data.annassign.annotation, indent + 2);
        if (node->data.annassign.value) {
            print_indent(indent + 1); printf("value:\n");
            ast_print(node->data.annassign.value, indent + 2);
        }
        break;
    case AST_DEL:
        printf("\n");
        print_list(node->data.del.targets, indent + 1);
        break;
    case AST_RETURN:
        printf("\n");
        if (node->data.ret.value)
            ast_print(node->data.ret.value, indent + 1);
        break;
    case AST_RAISE:
        printf("\n");
        if (node->data.raise.exc) {
            print_indent(indent + 1); printf("exc:\n");
            ast_print(node->data.raise.exc, indent + 2);
        }
        if (node->data.raise.cause) {
            print_indent(indent + 1); printf("cause:\n");
            ast_print(node->data.raise.cause, indent + 2);
        }
        break;
    case AST_GLOBAL:
    case AST_NONLOCAL:
        printf("\n");
        print_list(node->data.globalnonlocal.names, indent + 1);
        break;
    case AST_ASSERT:
        printf("\n");
        print_indent(indent + 1); printf("test:\n");
        ast_print(node->data.assert_stmt.test, indent + 2);
        if (node->data.assert_stmt.msg) {
            print_indent(indent + 1); printf("msg:\n");
            ast_print(node->data.assert_stmt.msg, indent + 2);
        }
        break;
    case AST_IMPORT:
        printf("\n");
        print_list(node->data.import.names, indent + 1);
        break;
    case AST_IMPORTFROM:
        printf(" (level=%d)\n", node->data.importfrom.level);
        if (node->data.importfrom.module) {
            print_indent(indent + 1); printf("module:\n");
            ast_print(node->data.importfrom.module, indent + 2);
        }
        if (node->data.importfrom.names) {
            print_indent(indent + 1); printf("names:\n");
            print_list(node->data.importfrom.names, indent + 2);
        } else {
            print_indent(indent + 1); printf("names: *\n");
        }
        break;
    case AST_ALIAS:
        if (node->data.alias.asname)
            printf(" as %s\n", node->data.alias.asname);
        else
            printf("\n");
        ast_print(node->data.alias.name, indent + 1);
        break;
    case AST_IF:
        printf("\n");
        print_indent(indent + 1); printf("test:\n");
        ast_print(node->data.if_stmt.test, indent + 2);
        print_indent(indent + 1); printf("body:\n");
        ast_print(node->data.if_stmt.body, indent + 2);
        if (node->data.if_stmt.elifs && node->data.if_stmt.elifs->count > 0) {
            print_indent(indent + 1); printf("elifs:\n");
            print_list(node->data.if_stmt.elifs, indent + 2);
        }
        if (node->data.if_stmt.orelse) {
            print_indent(indent + 1); printf("else:\n");
            ast_print(node->data.if_stmt.orelse, indent + 2);
        }
        break;
    case AST_ELIF:
        printf("\n");
        print_indent(indent + 1); printf("test:\n");
        ast_print(node->data.elif.test, indent + 2);
        print_indent(indent + 1); printf("body:\n");
        ast_print(node->data.elif.body, indent + 2);
        break;
    case AST_WHILE:
        printf("\n");
        print_indent(indent + 1); printf("test:\n");
        ast_print(node->data.while_stmt.test, indent + 2);
        print_indent(indent + 1); printf("body:\n");
        ast_print(node->data.while_stmt.body, indent + 2);
        if (node->data.while_stmt.orelse) {
            print_indent(indent + 1); printf("else:\n");
            ast_print(node->data.while_stmt.orelse, indent + 2);
        }
        break;
    case AST_FOR:
        printf("\n");
        print_indent(indent + 1); printf("target:\n");
        ast_print(node->data.for_stmt.target, indent + 2);
        print_indent(indent + 1); printf("iter:\n");
        ast_print(node->data.for_stmt.iter, indent + 2);
        print_indent(indent + 1); printf("body:\n");
        ast_print(node->data.for_stmt.body, indent + 2);
        if (node->data.for_stmt.orelse) {
            print_indent(indent + 1); printf("else:\n");
            ast_print(node->data.for_stmt.orelse, indent + 2);
        }
        break;
    case AST_TRY:
    case AST_TRY_STAR:
        printf("\n");
        print_indent(indent + 1); printf("body:\n");
        ast_print(node->data.try_stmt.body, indent + 2);
        if (node->data.try_stmt.handlers &&
            node->data.try_stmt.handlers->count > 0) {
            print_indent(indent + 1); printf("handlers:\n");
            print_list(node->data.try_stmt.handlers, indent + 2);
        }
        if (node->data.try_stmt.orelse) {
            print_indent(indent + 1); printf("else:\n");
            ast_print(node->data.try_stmt.orelse, indent + 2);
        }
        if (node->data.try_stmt.finalbody) {
            print_indent(indent + 1); printf("finally:\n");
            ast_print(node->data.try_stmt.finalbody, indent + 2);
        }
        break;
    case AST_EXCEPT:
        if (node->data.except.name)
            printf(" as %s\n", node->data.except.name);
        else
            printf("\n");
        if (node->data.except.type) {
            print_indent(indent + 1); printf("type:\n");
            ast_print(node->data.except.type, indent + 2);
        }
        print_indent(indent + 1); printf("body:\n");
        ast_print(node->data.except.body, indent + 2);
        break;
    case AST_WITH:
        printf("\n");
        print_indent(indent + 1); printf("items:\n");
        print_list(node->data.with_stmt.items, indent + 2);
        print_indent(indent + 1); printf("body:\n");
        ast_print(node->data.with_stmt.body, indent + 2);
        break;
    case AST_WITHITEM:
        printf("\n");
        print_indent(indent + 1); printf("context:\n");
        ast_print(node->data.withitem.context, indent + 2);
        if (node->data.withitem.var) {
            print_indent(indent + 1); printf("as:\n");
            ast_print(node->data.withitem.var, indent + 2);
        }
        break;
    case AST_FUNCDEF:
        printf(": %s\n", node->data.funcdef.name ? node->data.funcdef.name : "");
        if (node->data.funcdef.type_params &&
            node->data.funcdef.type_params->count > 0) {
            print_indent(indent + 1); printf("type_params:\n");
            print_list(node->data.funcdef.type_params, indent + 2);
        }
        if (node->data.funcdef.params && node->data.funcdef.params->count > 0) {
            print_indent(indent + 1); printf("params:\n");
            print_list(node->data.funcdef.params, indent + 2);
        }
        if (node->data.funcdef.returns) {
            print_indent(indent + 1); printf("returns:\n");
            ast_print(node->data.funcdef.returns, indent + 2);
        }
        print_indent(indent + 1); printf("body:\n");
        ast_print(node->data.funcdef.body, indent + 2);
        break;
    case AST_CLASSDEF:
        printf(": %s\n",
               node->data.classdef.name ? node->data.classdef.name : "");
        if (node->data.classdef.type_params &&
            node->data.classdef.type_params->count > 0) {
            print_indent(indent + 1); printf("type_params:\n");
            print_list(node->data.classdef.type_params, indent + 2);
        }
        if (node->data.classdef.bases && node->data.classdef.bases->count > 0) {
            print_indent(indent + 1); printf("bases:\n");
            print_list(node->data.classdef.bases, indent + 2);
        }
        print_indent(indent + 1); printf("body:\n");
        ast_print(node->data.classdef.body, indent + 2);
        break;
    case AST_TYPEALIAS:
        printf(": %s\n",
               node->data.typealias.name ? node->data.typealias.name : "");
        if (node->data.typealias.type_params &&
            node->data.typealias.type_params->count > 0) {
            print_indent(indent + 1); printf("type_params:\n");
            print_list(node->data.typealias.type_params, indent + 2);
        }
        print_indent(indent + 1); printf("value:\n");
        ast_print(node->data.typealias.value, indent + 2);
        break;
    case AST_TYPEVAR:
        printf(": %s\n",
               node->data.typeparam.name ? node->data.typeparam.name : "");
        if (node->data.typeparam.bound) {
            print_indent(indent + 1); printf("bound:\n");
            ast_print(node->data.typeparam.bound, indent + 2);
        }
        break;
    case AST_TYPEVARTUPLE:
        printf(": *%s\n",
               node->data.typeparam.name ? node->data.typeparam.name : "");
        break;
    case AST_PARAMSPEC:
        printf(": **%s\n",
               node->data.typeparam.name ? node->data.typeparam.name : "");
        break;
    case AST_MATCH:
        printf("\n");
        print_indent(indent + 1); printf("subject:\n");
        ast_print(node->data.match_stmt.subject, indent + 2);
        print_indent(indent + 1); printf("cases:\n");
        print_list(node->data.match_stmt.cases, indent + 2);
        break;
    case AST_MATCH_CASE:
        printf("\n");
        print_indent(indent + 1); printf("pattern:\n");
        ast_print(node->data.match_case.pattern, indent + 2);
        if (node->data.match_case.guard) {
            print_indent(indent + 1); printf("guard:\n");
            ast_print(node->data.match_case.guard, indent + 2);
        }
        print_indent(indent + 1); printf("body:\n");
        ast_print(node->data.match_case.body, indent + 2);
        break;
    case AST_MATCH_VALUE:
    case AST_MATCH_SINGLETON:
        printf("\n");
        ast_print(node->data.expr_stmt.value, indent + 1);
        break;
    case AST_MATCH_SEQUENCE:
    case AST_MATCH_OR:
        printf("\n");
        print_list(node->data.list.elts, indent + 1);
        break;
    case AST_MATCH_MAPPING:
        if (node->data.match_mapping.rest)
            printf(" (**%s)\n", node->data.match_mapping.rest);
        else
            printf("\n");
        for (int i = 0; i < node->data.match_mapping.keys->count; i++) {
            print_indent(indent + 1); printf("key:\n");
            ast_print(node->data.match_mapping.keys->items[i], indent + 2);
            print_indent(indent + 1); printf("pattern:\n");
            ast_print(node->data.match_mapping.patterns->items[i], indent + 2);
        }
        break;
    case AST_MATCH_CLASS:
        printf("\n");
        print_indent(indent + 1); printf("cls:\n");
        ast_print(node->data.match_class.cls, indent + 2);
        if (node->data.match_class.patterns &&
            node->data.match_class.patterns->count > 0) {
            print_indent(indent + 1); printf("patterns:\n");
            print_list(node->data.match_class.patterns, indent + 2);
        }
        if (node->data.match_class.kwd_attrs &&
            node->data.match_class.kwd_attrs->count > 0) {
            print_indent(indent + 1); printf("kwd_patterns:\n");
            for (int i = 0; i < node->data.match_class.kwd_attrs->count; i++) {
                ast_print(node->data.match_class.kwd_attrs->items[i],
                          indent + 2);
                ast_print(node->data.match_class.kwd_patterns->items[i],
                          indent + 3);
            }
        }
        break;
    case AST_MATCH_STAR:
        printf(": *%s\n", node->data.name.id ? node->data.name.id : "_");
        break;
    case AST_MATCH_AS:
        printf(": %s\n", node->data.match_as.name ? node->data.match_as.name : "_");
        if (node->data.match_as.pattern)
            ast_print(node->data.match_as.pattern, indent + 1);
        break;
    case AST_DECORATED:
        printf("\n");
        print_indent(indent + 1); printf("decorators:\n");
        print_list(node->data.decorated.decorators, indent + 2);
        ast_print(node->data.decorated.def, indent + 1);
        break;
    case AST_ASYNC:
        printf("\n");
        ast_print(node->data.async.stmt, indent + 1);
        break;
    case AST_PARAM:
    case AST_PARAM_STAR:
    case AST_PARAM_KWARGS:
        printf(": %s%s\n",
               node->kind == AST_PARAM_STAR ? "*" :
               (node->kind == AST_PARAM_KWARGS ? "**" : ""),
               node->data.param.name ? node->data.param.name : "");
        if (node->data.param.annotation) {
            print_indent(indent + 1); printf("annotation:\n");
            ast_print(node->data.param.annotation, indent + 2);
        }
        if (node->data.param.default_val) {
            print_indent(indent + 1); printf("default:\n");
            ast_print(node->data.param.default_val, indent + 2);
        }
        break;
    case AST_COMPREHENSION:
        printf("%s\n", node->data.comprehension.is_async ? " (async)" : "");
        print_indent(indent + 1); printf("target:\n");
        ast_print(node->data.comprehension.target, indent + 2);
        print_indent(indent + 1); printf("iter:\n");
        ast_print(node->data.comprehension.iter, indent + 2);
        if (node->data.comprehension.next)
            ast_print(node->data.comprehension.next, indent + 1);
        break;
    case AST_COMPIF:
        printf("\n");
        ast_print(node->data.compif.test, indent + 1);
        if (node->data.compif.next)
            ast_print(node->data.compif.next, indent + 1);
        break;
    case AST_TRAILER_CALL:
    case AST_TRAILER_SUBSCRIPT:
    case AST_TRAILER_ATTR:
        printf("\n");
        break;
    case AST_MODULE:
    case AST_STMTLIST:
        printf("\n");
        print_list(node->data.module.body, indent + 1);
        break;
    }
}

/* ========== Graphviz DOT Printer ========== */

static void dot_escape(FILE *out, const char *s) {
    if (!s)
        return;
    for (; *s; s++) {
        unsigned char c = (unsigned char)*s;
        if (c == '"' || c == '\\') {
            fputc('\\', out);
            fputc(c, out);
        } else if (c == '\n') {
            fputs("\\n", out);
        } else if (c == '\t') {
            fputs("\\t", out);
        } else if (c >= 0x20 && c <= 0x7e) {
            fputc(c, out);
        } else {
            fprintf(out, "\\\\x%02x", c);
        }
    }
}

static int dot_emit(AstNode *node, FILE *out, int *next_id);

static void dot_edge(FILE *out, int parent, AstNode *child,
                     const char *label, int *next_id) {
    if (!child)
        return;
    int cid = dot_emit(child, out, next_id);
    if (label)
        fprintf(out, "  n%d -> n%d [label=\"%s\"];\n", parent, cid, label);
    else
        fprintf(out, "  n%d -> n%d;\n", parent, cid);
}

static void dot_edge_list(FILE *out, int parent, AstList *list,
                          const char *label, int *next_id) {
    if (!list)
        return;
    for (int i = 0; i < list->count; i++)
        dot_edge(out, parent, list->items[i], label, next_id);
}

static int dot_emit(AstNode *node, FILE *out, int *next_id) {
    int id = (*next_id)++;
    fprintf(out, "  n%d [label=\"%s", id, ast_kind_name(node->kind));

    switch (node->kind) {
    case AST_INT:
        fprintf(out, ": %llu", node->data.int_val);
        break;
    case AST_FLOAT:
        fprintf(out, ": %g", node->data.float_val);
        break;
    case AST_COMPLEX:
        fprintf(out, ": %gj", node->data.float_val);
        break;
    case AST_BOOL:
        fprintf(out, ": %s", node->data.bool_val ? "True" : "False");
        break;
    case AST_STRING:
        fputs(": ", out);
        dot_escape(out, node->data.str_val);
        break;
    case AST_NAME:
        fputs(": ", out);
        dot_escape(out, node->data.name.id);
        break;
    case AST_BINOP:
        fputs(": ", out);
        dot_escape(out, op_name(node->data.binop.op));
        break;
    case AST_UNARYOP:
        fputs(": ", out);
        dot_escape(out, op_name(node->data.unaryop.op));
        break;
    case AST_BOOLOP:
        fputs(": ", out);
        dot_escape(out, op_name(node->data.boolop.op));
        break;
    case AST_AUGASSIGN:
        fputs(": ", out);
        dot_escape(out, op_name(node->data.augassign.op));
        fputc('=', out);
        break;
    case AST_ATTRIBUTE:
        fputs(": .", out);
        dot_escape(out, node->data.attribute.attr);
        break;
    case AST_FUNCDEF:
        fputs(": ", out);
        dot_escape(out, node->data.funcdef.name);
        break;
    case AST_CLASSDEF:
        fputs(": ", out);
        dot_escape(out, node->data.classdef.name);
        break;
    case AST_PARAM:
    case AST_PARAM_STAR:
    case AST_PARAM_KWARGS:
        fputs(": ", out);
        dot_escape(out, node->data.param.name);
        break;
    case AST_KEYWORD:
        fputs(": ", out);
        dot_escape(out, node->data.keyword.arg);
        break;
    case AST_TYPEALIAS:
        fputs(": ", out);
        dot_escape(out, node->data.typealias.name);
        break;
    case AST_TYPEVAR:
    case AST_TYPEVARTUPLE:
    case AST_PARAMSPEC:
        fputs(": ", out);
        dot_escape(out, node->data.typeparam.name);
        break;
    case AST_MATCH_STAR:
        fputs(": *", out);
        dot_escape(out, node->data.name.id ? node->data.name.id : "_");
        break;
    case AST_MATCH_AS:
        fputs(": ", out);
        dot_escape(out, node->data.match_as.name ? node->data.match_as.name : "_");
        break;
    default:
        break;
    }
    fputs("\"];\n", out);

    switch (node->kind) {
    case AST_BINOP:
        dot_edge(out, id, node->data.binop.left, "L", next_id);
        dot_edge(out, id, node->data.binop.right, "R", next_id);
        break;
    case AST_UNARYOP:
        dot_edge(out, id, node->data.unaryop.operand, NULL, next_id);
        break;
    case AST_COMPARE:
        dot_edge(out, id, node->data.compare.left, "lhs", next_id);
        dot_edge_list(out, id, node->data.compare.comparators, "cmp", next_id);
        break;
    case AST_BOOLOP:
        dot_edge(out, id, node->data.boolop.left, "L", next_id);
        dot_edge(out, id, node->data.boolop.right, "R", next_id);
        break;
    case AST_CALL:
        dot_edge(out, id, node->data.call.func, "func", next_id);
        dot_edge_list(out, id, node->data.call.args, "arg", next_id);
        break;
    case AST_SUBSCRIPT:
        dot_edge(out, id, node->data.subscript.value, "obj", next_id);
        dot_edge(out, id, node->data.subscript.slice, "slice", next_id);
        break;
    case AST_ATTRIBUTE:
        dot_edge(out, id, node->data.attribute.value, NULL, next_id);
        break;
    case AST_SLICE:
        dot_edge(out, id, node->data.slice.lower, "lo", next_id);
        dot_edge(out, id, node->data.slice.upper, "hi", next_id);
        dot_edge(out, id, node->data.slice.step, "step", next_id);
        break;
    case AST_LIST:
    case AST_TUPLE:
    case AST_SET:
        dot_edge_list(out, id, node->data.list.elts, NULL, next_id);
        break;
    case AST_DICT:
        for (int i = 0; i < node->data.dict.keys->count; i++) {
            dot_edge(out, id, node->data.dict.keys->items[i], "k", next_id);
            dot_edge(out, id, node->data.dict.values->items[i], "v", next_id);
        }
        break;
    case AST_LISTCOMP:
    case AST_SETCOMP:
    case AST_GENEXP:
        dot_edge(out, id, node->data.comp.elt, "elt", next_id);
        dot_edge(out, id, node->data.comp.comp, "comp", next_id);
        break;
    case AST_DICTCOMP:
        dot_edge(out, id, node->data.dictcomp.key, "k", next_id);
        dot_edge(out, id, node->data.dictcomp.value, "v", next_id);
        dot_edge(out, id, node->data.dictcomp.comp, "comp", next_id);
        break;
    case AST_LAMBDA:
        dot_edge_list(out, id, node->data.lambda.params, "param", next_id);
        dot_edge(out, id, node->data.lambda.body, "body", next_id);
        break;
    case AST_IFEXP:
        dot_edge(out, id, node->data.ifexp.test, "if", next_id);
        dot_edge(out, id, node->data.ifexp.body, "then", next_id);
        dot_edge(out, id, node->data.ifexp.orelse, "else", next_id);
        break;
    case AST_STARRED:
    case AST_KWARG:
        dot_edge(out, id, node->data.starred.value, NULL, next_id);
        break;
    case AST_AWAIT:
    case AST_YIELD:
    case AST_YIELDFROM:
        dot_edge(out, id, node->data.awaityield.value, NULL, next_id);
        break;
    case AST_NAMEDEXPR:
        dot_edge(out, id, node->data.namedexpr.target, "target", next_id);
        dot_edge(out, id, node->data.namedexpr.value, "val", next_id);
        break;
    case AST_STRCONCAT:
        dot_edge(out, id, node->data.strconcat.left, NULL, next_id);
        dot_edge(out, id, node->data.strconcat.right, NULL, next_id);
        break;
    case AST_KEYWORD:
        dot_edge(out, id, node->data.keyword.value, NULL, next_id);
        break;
    case AST_EXPR_STMT:
        dot_edge(out, id, node->data.expr_stmt.value, NULL, next_id);
        break;
    case AST_ASSIGN:
        dot_edge_list(out, id, node->data.assign.targets, "lhs", next_id);
        dot_edge(out, id, node->data.assign.value, "rhs", next_id);
        break;
    case AST_AUGASSIGN:
        dot_edge(out, id, node->data.augassign.target, "lhs", next_id);
        dot_edge(out, id, node->data.augassign.value, "rhs", next_id);
        break;
    case AST_ANNASSIGN:
        dot_edge(out, id, node->data.annassign.target, "target", next_id);
        dot_edge(out, id, node->data.annassign.annotation, "ann", next_id);
        dot_edge(out, id, node->data.annassign.value, "val", next_id);
        break;
    case AST_DEL:
        dot_edge_list(out, id, node->data.del.targets, NULL, next_id);
        break;
    case AST_RETURN:
        dot_edge(out, id, node->data.ret.value, NULL, next_id);
        break;
    case AST_RAISE:
        dot_edge(out, id, node->data.raise.exc, "exc", next_id);
        dot_edge(out, id, node->data.raise.cause, "from", next_id);
        break;
    case AST_GLOBAL:
    case AST_NONLOCAL:
        dot_edge_list(out, id, node->data.globalnonlocal.names, NULL, next_id);
        break;
    case AST_ASSERT:
        dot_edge(out, id, node->data.assert_stmt.test, "test", next_id);
        dot_edge(out, id, node->data.assert_stmt.msg, "msg", next_id);
        break;
    case AST_IMPORT:
        dot_edge_list(out, id, node->data.import.names, NULL, next_id);
        break;
    case AST_IMPORTFROM:
        dot_edge(out, id, node->data.importfrom.module, "mod", next_id);
        dot_edge_list(out, id, node->data.importfrom.names, "name", next_id);
        break;
    case AST_ALIAS:
        dot_edge(out, id, node->data.alias.name, NULL, next_id);
        break;
    case AST_IF:
        dot_edge(out, id, node->data.if_stmt.test, "test", next_id);
        dot_edge(out, id, node->data.if_stmt.body, "body", next_id);
        dot_edge_list(out, id, node->data.if_stmt.elifs, "elif", next_id);
        dot_edge(out, id, node->data.if_stmt.orelse, "else", next_id);
        break;
    case AST_ELIF:
        dot_edge(out, id, node->data.elif.test, "test", next_id);
        dot_edge(out, id, node->data.elif.body, "body", next_id);
        break;
    case AST_WHILE:
        dot_edge(out, id, node->data.while_stmt.test, "test", next_id);
        dot_edge(out, id, node->data.while_stmt.body, "body", next_id);
        dot_edge(out, id, node->data.while_stmt.orelse, "else", next_id);
        break;
    case AST_FOR:
        dot_edge(out, id, node->data.for_stmt.target, "target", next_id);
        dot_edge(out, id, node->data.for_stmt.iter, "iter", next_id);
        dot_edge(out, id, node->data.for_stmt.body, "body", next_id);
        dot_edge(out, id, node->data.for_stmt.orelse, "else", next_id);
        break;
    case AST_TRY:
    case AST_TRY_STAR:
        dot_edge(out, id, node->data.try_stmt.body, "body", next_id);
        dot_edge_list(out, id, node->data.try_stmt.handlers, "except", next_id);
        dot_edge(out, id, node->data.try_stmt.orelse, "else", next_id);
        dot_edge(out, id, node->data.try_stmt.finalbody, "finally", next_id);
        break;
    case AST_EXCEPT:
        dot_edge(out, id, node->data.except.type, "type", next_id);
        dot_edge(out, id, node->data.except.body, "body", next_id);
        break;
    case AST_WITH:
        dot_edge_list(out, id, node->data.with_stmt.items, "item", next_id);
        dot_edge(out, id, node->data.with_stmt.body, "body", next_id);
        break;
    case AST_WITHITEM:
        dot_edge(out, id, node->data.withitem.context, "ctx", next_id);
        dot_edge(out, id, node->data.withitem.var, "as", next_id);
        break;
    case AST_FUNCDEF:
        dot_edge_list(out, id, node->data.funcdef.type_params, "tparam", next_id);
        dot_edge_list(out, id, node->data.funcdef.params, "param", next_id);
        dot_edge(out, id, node->data.funcdef.returns, "ret", next_id);
        dot_edge(out, id, node->data.funcdef.body, "body", next_id);
        break;
    case AST_CLASSDEF:
        dot_edge_list(out, id, node->data.classdef.type_params, "tparam", next_id);
        dot_edge_list(out, id, node->data.classdef.bases, "base", next_id);
        dot_edge(out, id, node->data.classdef.body, "body", next_id);
        break;
    case AST_JOINEDSTR:
        dot_edge_list(out, id, node->data.joinedstr.values, NULL, next_id);
        break;
    case AST_FORMATTEDVALUE:
        dot_edge(out, id, node->data.formattedvalue.value, "val", next_id);
        dot_edge(out, id, node->data.formattedvalue.format_spec, "spec", next_id);
        break;
    case AST_TYPEALIAS:
        dot_edge_list(out, id, node->data.typealias.type_params, "tparam", next_id);
        dot_edge(out, id, node->data.typealias.value, "val", next_id);
        break;
    case AST_TYPEVAR:
        dot_edge(out, id, node->data.typeparam.bound, "bound", next_id);
        break;
    case AST_MATCH:
        dot_edge(out, id, node->data.match_stmt.subject, "subj", next_id);
        dot_edge_list(out, id, node->data.match_stmt.cases, "case", next_id);
        break;
    case AST_MATCH_CASE:
        dot_edge(out, id, node->data.match_case.pattern, "pat", next_id);
        dot_edge(out, id, node->data.match_case.guard, "if", next_id);
        dot_edge(out, id, node->data.match_case.body, "body", next_id);
        break;
    case AST_MATCH_VALUE:
    case AST_MATCH_SINGLETON:
        dot_edge(out, id, node->data.expr_stmt.value, NULL, next_id);
        break;
    case AST_MATCH_SEQUENCE:
    case AST_MATCH_OR:
        dot_edge_list(out, id, node->data.list.elts, NULL, next_id);
        break;
    case AST_MATCH_MAPPING:
        for (int i = 0; i < node->data.match_mapping.keys->count; i++) {
            dot_edge(out, id, node->data.match_mapping.keys->items[i],
                     "k", next_id);
            dot_edge(out, id, node->data.match_mapping.patterns->items[i],
                     "p", next_id);
        }
        break;
    case AST_MATCH_CLASS:
        dot_edge(out, id, node->data.match_class.cls, "cls", next_id);
        dot_edge_list(out, id, node->data.match_class.patterns, "pos", next_id);
        dot_edge_list(out, id, node->data.match_class.kwd_patterns,
                      "kw", next_id);
        break;
    case AST_MATCH_AS:
        dot_edge(out, id, node->data.match_as.pattern, NULL, next_id);
        break;
    case AST_DECORATED:
        dot_edge_list(out, id, node->data.decorated.decorators, "dec", next_id);
        dot_edge(out, id, node->data.decorated.def, "def", next_id);
        break;
    case AST_ASYNC:
        dot_edge(out, id, node->data.async.stmt, NULL, next_id);
        break;
    case AST_PARAM:
    case AST_PARAM_STAR:
    case AST_PARAM_KWARGS:
        dot_edge(out, id, node->data.param.annotation, "ann", next_id);
        dot_edge(out, id, node->data.param.default_val, "def", next_id);
        break;
    case AST_COMPREHENSION:
        dot_edge(out, id, node->data.comprehension.target, "target", next_id);
        dot_edge(out, id, node->data.comprehension.iter, "iter", next_id);
        dot_edge(out, id, node->data.comprehension.next, "next", next_id);
        break;
    case AST_COMPIF:
        dot_edge(out, id, node->data.compif.test, "if", next_id);
        dot_edge(out, id, node->data.compif.next, "next", next_id);
        break;
    case AST_MODULE:
    case AST_STMTLIST:
        dot_edge_list(out, id, node->data.module.body, NULL, next_id);
        break;
    default:
        break;
    }

    return id;
}

void ast_print_dot(AstNode *node, FILE *out) {
    int next_id = 0;
    fputs("digraph AST {\n", out);
    fputs("  node [shape=box, fontname=\"Courier\"];\n", out);
    if (node)
        dot_emit(node, out, &next_id);
    fputs("}\n", out);
}
