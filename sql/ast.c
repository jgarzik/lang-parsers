/*
 * ast.c - SQL:1999 AST Implementation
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
    if (!s) return NULL;
    size_t len = strlen(s) + 1;
    char *copy = (char *)arena_alloc(len);
    memcpy(copy, s, len);
    return copy;
}

char *ast_qualified_name_join(const AstNode *qn) {
    if (!qn) return NULL;
    if (qn->kind == AST_IDENT) {
        return ast_strdup(qn->data.ident.name);
    }
    if (qn->kind != AST_QUALIFIED_NAME && qn->kind != AST_COLUMN_REF) {
        return NULL;
    }
    AstList *parts = qn->data.qualified_name.parts;
    if (!parts || parts->count == 0) return ast_strdup("");
    size_t total = 0;
    for (int i = 0; i < parts->count; i++) {
        AstNode *p = parts->items[i];
        if (p && p->kind == AST_IDENT && p->data.ident.name) {
            total += strlen(p->data.ident.name);
        }
        if (i + 1 < parts->count) total++;
    }
    char *buf = (char *)arena_alloc(total + 1);
    char *dst = buf;
    for (int i = 0; i < parts->count; i++) {
        AstNode *p = parts->items[i];
        if (p && p->kind == AST_IDENT && p->data.ident.name) {
            size_t len = strlen(p->data.ident.name);
            memcpy(dst, p->data.ident.name, len);
            dst += len;
        }
        if (i + 1 < parts->count) *dst++ = '.';
    }
    *dst = '\0';
    return buf;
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

/* ========== Helper Functions ========== */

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
    l->items = NULL;
    l->count = 0;
    l->capacity = 0;
    l->next_alloc = all_lists;
    all_lists = l;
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

/* ========== Literal Constructors ========== */

AstNode *ast_int_lit(long long value) {
    AstNode *n = alloc_node(AST_INT_LIT);
    n->data.int_val = value;
    return n;
}

AstNode *ast_decimal_lit(double value) {
    AstNode *n = alloc_node(AST_DECIMAL_LIT);
    n->data.decimal_val = value;
    return n;
}

AstNode *ast_string_lit(const char *value) {
    AstNode *n = alloc_node(AST_STRING_LIT);
    n->data.str_val = dup_str(value);
    return n;
}

AstNode *ast_bool_lit(bool value) {
    AstNode *n = alloc_node(AST_BOOL_LIT);
    n->data.bool_val = value;
    return n;
}

AstNode *ast_null_lit(void) {
    return alloc_node(AST_NULL_LIT);
}

AstNode *ast_date_lit(const char *value) {
    AstNode *n = alloc_node(AST_DATE_LIT);
    n->data.str_val = dup_str(value);
    return n;
}

AstNode *ast_time_lit(const char *value) {
    AstNode *n = alloc_node(AST_TIME_LIT);
    n->data.str_val = dup_str(value);
    return n;
}

AstNode *ast_timestamp_lit(const char *value) {
    AstNode *n = alloc_node(AST_TIMESTAMP_LIT);
    n->data.str_val = dup_str(value);
    return n;
}

AstNode *ast_interval_lit(const char *value) {
    AstNode *n = alloc_node(AST_INTERVAL_LIT);
    n->data.str_val = dup_str(value);
    return n;
}

AstNode *ast_bit_lit(const char *value) {
    AstNode *n = alloc_node(AST_BIT_LIT);
    n->data.str_val = dup_str(value);
    return n;
}

AstNode *ast_hex_lit(const char *value) {
    AstNode *n = alloc_node(AST_HEX_LIT);
    n->data.str_val = dup_str(value);
    return n;
}

AstNode *ast_param_marker(void) {
    return alloc_node(AST_PARAM_MARKER);
}

/* ========== Name Constructors ========== */

AstNode *ast_ident(const char *name) {
    AstNode *n = alloc_node(AST_IDENT);
    n->data.ident.name = dup_str(name);
    return n;
}

AstNode *ast_qualified_name(AstList *parts) {
    AstNode *n = alloc_node(AST_QUALIFIED_NAME);
    n->data.qualified_name.parts = parts ? parts : ast_list_new();
    return n;
}

AstNode *ast_column_ref(AstList *parts) {
    AstNode *n = alloc_node(AST_COLUMN_REF);
    n->data.qualified_name.parts = parts ? parts : ast_list_new();
    return n;
}

AstNode *ast_star(void) {
    return alloc_node(AST_STAR);
}

AstNode *ast_qualified_star(AstList *qualifier) {
    AstNode *n = alloc_node(AST_QUALIFIED_STAR);
    n->data.qualified_name.parts = qualifier ? qualifier : ast_list_new();
    return n;
}

/* ========== Expression Constructors ========== */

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

AstNode *ast_between(AstNode *expr, AstNode *low, AstNode *high, bool negated, bool symmetric) {
    AstNode *n = alloc_node(negated ? AST_NOT_BETWEEN : AST_BETWEEN);
    n->data.between.expr = expr;
    n->data.between.low = low;
    n->data.between.high = high;
    n->data.between.symmetric = symmetric;
    return n;
}

AstNode *ast_in_list(AstNode *expr, AstList *values, bool negated) {
    AstNode *n = alloc_node(negated ? AST_NOT_IN_LIST : AST_IN_LIST);
    n->data.in_list.expr = expr;
    n->data.in_list.values = values ? values : ast_list_new();
    return n;
}

AstNode *ast_in_subquery(AstNode *expr, AstNode *subquery, bool negated) {
    AstNode *n = alloc_node(negated ? AST_NOT_IN_SUBQUERY : AST_IN_SUBQUERY);
    n->data.in_subquery.expr = expr;
    n->data.in_subquery.subquery = subquery;
    return n;
}

AstNode *ast_like(AstNode *expr, AstNode *pattern, AstNode *escape, bool negated) {
    AstNode *n = alloc_node(negated ? AST_NOT_LIKE : AST_LIKE);
    n->data.like.expr = expr;
    n->data.like.pattern = pattern;
    n->data.like.escape = escape;
    return n;
}

AstNode *ast_similar_to(AstNode *expr, AstNode *pattern, AstNode *escape, bool negated) {
    AstNode *n = alloc_node(negated ? AST_NOT_SIMILAR_TO : AST_SIMILAR_TO);
    n->data.like.expr = expr;
    n->data.like.pattern = pattern;
    n->data.like.escape = escape;
    return n;
}

AstNode *ast_is_null(AstNode *expr, bool negated) {
    AstNode *n = alloc_node(negated ? AST_IS_NOT_NULL : AST_IS_NULL);
    n->data.is_pred.expr = expr;
    return n;
}

AstNode *ast_is_bool(AstNode *expr, AstKind kind) {
    AstNode *n = alloc_node(kind);
    n->data.is_pred.expr = expr;
    return n;
}

AstNode *ast_exists(AstNode *subquery) {
    AstNode *n = alloc_node(AST_EXISTS);
    n->data.exists_pred.subquery = subquery;
    return n;
}

AstNode *ast_unique_pred(AstNode *subquery) {
    AstNode *n = alloc_node(AST_UNIQUE_PRED);
    n->data.exists_pred.subquery = subquery;
    return n;
}

AstNode *ast_overlaps(AstNode *left, AstNode *right) {
    AstNode *n = alloc_node(AST_OVERLAPS);
    n->data.overlaps.left = left;
    n->data.overlaps.right = right;
    return n;
}

AstNode *ast_quantified_comp(Operator op, QuantifierType quant, AstNode *left, AstNode *subquery) {
    AstNode *n = alloc_node(AST_QUANTIFIED_COMP);
    n->data.quant_comp.op = op;
    n->data.quant_comp.quant = quant;
    n->data.quant_comp.left = left;
    n->data.quant_comp.subquery = subquery;
    return n;
}

AstNode *ast_is_distinct_from(AstNode *left, AstNode *right) {
    AstNode *n = alloc_node(AST_IS_DISTINCT_FROM);
    n->data.overlaps.left = left;
    n->data.overlaps.right = right;
    return n;
}

AstNode *ast_is_not_distinct_from(AstNode *left, AstNode *right) {
    AstNode *n = alloc_node(AST_IS_NOT_DISTINCT_FROM);
    n->data.overlaps.left = left;
    n->data.overlaps.right = right;
    return n;
}

AstNode *ast_is_of(AstNode *expr, AstList *type_list, bool negated) {
    AstNode *n = alloc_node(negated ? AST_IS_NOT_OF : AST_IS_OF);
    n->data.is_of.expr = expr;
    n->data.is_of.type_list = type_list ? type_list : ast_list_new();
    return n;
}

AstNode *ast_treat(AstNode *expr, AstNode *target_type) {
    AstNode *n = alloc_node(AST_TREAT);
    n->data.treat.expr = expr;
    n->data.treat.target_type = target_type;
    return n;
}

AstNode *ast_specifictype(AstNode *expr) {
    AstNode *n = alloc_node(AST_SPECIFICTYPE);
    n->data.specifictype.expr = expr;
    return n;
}

/* ========== Object-Relational Constructors ========== */

AstNode *ast_method_invocation(AstNode *object, const char *method_name, AstList *args) {
    AstNode *n = alloc_node(AST_METHOD_INVOCATION);
    n->data.method_invocation.object = object;
    n->data.method_invocation.method_name = method_name ? dup_str(method_name) : NULL;
    n->data.method_invocation.args = args;
    return n;
}

AstNode *ast_static_method(const char *type_name, const char *method_name, AstList *args) {
    AstNode *n = alloc_node(AST_STATIC_METHOD);
    n->data.static_method.type_name = type_name ? dup_str(type_name) : NULL;
    n->data.static_method.method_name = method_name ? dup_str(method_name) : NULL;
    n->data.static_method.args = args;
    return n;
}

AstNode *ast_new_expr(const char *constructor_name, AstList *args) {
    AstNode *n = alloc_node(AST_NEW);
    n->data.new_expr.constructor_name = constructor_name ? dup_str(constructor_name) : NULL;
    n->data.new_expr.args = args;
    return n;
}

AstNode *ast_dereference_op(AstNode *expr, const char *attr_name) {
    AstNode *n = alloc_node(AST_DEREFERENCE_OP);
    n->data.dereference_op.expr = expr;
    n->data.dereference_op.attr_name = attr_name ? dup_str(attr_name) : NULL;
    return n;
}

/* ========== Module/Transform Constructors ========== */

AstNode *ast_create_module(const char *name, const char *charset, const char *schema, AstNode *path, AstList *contents) {
    AstNode *n = alloc_node(AST_CREATE_MODULE);
    n->data.create_module.module_name = name ? dup_str(name) : NULL;
    n->data.create_module.charset = charset ? dup_str(charset) : NULL;
    n->data.create_module.schema_name = schema ? dup_str(schema) : NULL;
    n->data.create_module.path_spec = path;
    n->data.create_module.contents = contents;
    return n;
}

AstNode *ast_drop_module(const char *name, bool cascade) {
    AstNode *n = alloc_node(AST_DROP_MODULE);
    n->data.drop_module.module_name = name ? dup_str(name) : NULL;
    n->data.drop_module.cascade = cascade;
    return n;
}

AstNode *ast_create_transform(AstNode *type_name, AstList *transform_groups) {
    AstNode *n = alloc_node(AST_CREATE_TRANSFORM);
    n->data.create_transform.type_name = type_name;
    n->data.create_transform.transform_groups = transform_groups;
    return n;
}

AstNode *ast_drop_transform(bool drop_all, const char *group_name, AstNode *type_name, bool cascade) {
    AstNode *n = alloc_node(AST_DROP_TRANSFORM);
    n->data.drop_transform.drop_all = drop_all;
    n->data.drop_transform.group_name = group_name ? dup_str(group_name) : NULL;
    n->data.drop_transform.type_name = type_name;
    n->data.drop_transform.cascade = cascade;
    return n;
}

AstNode *ast_transform_group(const char *group_name, AstList *elements) {
    AstNode *n = alloc_node(AST_TRANSFORM_GROUP);
    n->data.transform_group.group_name = group_name ? dup_str(group_name) : NULL;
    n->data.transform_group.elements = elements;
    return n;
}

AstNode *ast_transform_element(bool to_sql, AstNode *routine) {
    AstNode *n = alloc_node(AST_TRANSFORM_ELEMENT);
    n->data.transform_element.to_sql = to_sql;
    n->data.transform_element.routine = routine;
    return n;
}

AstNode *ast_free_locator(AstList *locators) {
    AstNode *n = alloc_node(AST_FREE_LOCATOR);
    n->data.locator_stmt.locators = locators;
    return n;
}

AstNode *ast_hold_locator(AstList *locators) {
    AstNode *n = alloc_node(AST_HOLD_LOCATOR);
    n->data.locator_stmt.locators = locators;
    return n;
}

/* ========== CASE Constructors ========== */

AstNode *ast_case_simple(AstNode *operand, AstList *when_clauses, AstNode *else_result) {
    AstNode *n = alloc_node(AST_CASE_SIMPLE);
    n->data.case_simple.operand = operand;
    n->data.case_simple.when_clauses = when_clauses ? when_clauses : ast_list_new();
    n->data.case_simple.else_result = else_result;
    return n;
}

AstNode *ast_case_searched(AstList *when_clauses, AstNode *else_result) {
    AstNode *n = alloc_node(AST_CASE_SEARCHED);
    n->data.case_searched.when_clauses = when_clauses ? when_clauses : ast_list_new();
    n->data.case_searched.else_result = else_result;
    return n;
}

AstNode *ast_when_clause(AstNode *when_expr, AstNode *then_result) {
    AstNode *n = alloc_node(AST_WHEN_CLAUSE);
    n->data.when_clause.when_expr = when_expr;
    n->data.when_clause.then_result = then_result;
    return n;
}

/* ========== Function Constructors ========== */

AstNode *ast_func_call(const char *name, AstList *args) {
    AstNode *n = alloc_node(AST_FUNC_CALL);
    n->data.func_call.name = dup_str(name);
    n->data.func_call.args = args ? args : ast_list_new();
    return n;
}

AstNode *ast_aggregate(AggregateType agg_type, bool is_distinct, AstNode *expr) {
    AstNode *n = alloc_node(AST_AGGREGATE);
    n->data.aggregate.agg_type = agg_type;
    n->data.aggregate.is_distinct = is_distinct;
    n->data.aggregate.expr = expr;
    return n;
}

AstNode *ast_cast(AstNode *expr, AstNode *data_type) {
    AstNode *n = alloc_node(AST_CAST);
    n->data.cast.expr = expr;
    n->data.cast.data_type = data_type;
    return n;
}

AstNode *ast_coalesce(AstList *args) {
    AstNode *n = alloc_node(AST_COALESCE);
    n->data.coalesce.args = args ? args : ast_list_new();
    return n;
}

AstNode *ast_nullif(AstNode *expr1, AstNode *expr2) {
    AstNode *n = alloc_node(AST_NULLIF);
    n->data.nullif.expr1 = expr1;
    n->data.nullif.expr2 = expr2;
    return n;
}

AstNode *ast_extract(IntervalField field, AstNode *source) {
    AstNode *n = alloc_node(AST_EXTRACT);
    n->data.extract.field = field;
    n->data.extract.source = source;
    return n;
}

AstNode *ast_substring(AstNode *str, AstNode *start, AstNode *length) {
    AstNode *n = alloc_node(AST_SUBSTRING);
    n->data.substring.str = str;
    n->data.substring.start = start;
    n->data.substring.length = length;
    return n;
}

AstNode *ast_trim(TrimSpec spec, AstNode *trim_char, AstNode *source) {
    AstNode *n = alloc_node(AST_TRIM);
    n->data.trim.spec = spec;
    n->data.trim.trim_char = trim_char;
    n->data.trim.source = source;
    return n;
}

AstNode *ast_position(AstNode *search, AstNode *source) {
    AstNode *n = alloc_node(AST_POSITION);
    n->data.position.search = search;
    n->data.position.source = source;
    return n;
}

AstNode *ast_upper(AstNode *expr) {
    AstNode *n = alloc_node(AST_UPPER);
    n->data.is_pred.expr = expr;
    return n;
}

AstNode *ast_lower(AstNode *expr) {
    AstNode *n = alloc_node(AST_LOWER);
    n->data.is_pred.expr = expr;
    return n;
}

AstNode *ast_char_length(AstNode *expr) {
    AstNode *n = alloc_node(AST_CHAR_LENGTH);
    n->data.is_pred.expr = expr;
    return n;
}

AstNode *ast_octet_length(AstNode *expr) {
    AstNode *n = alloc_node(AST_OCTET_LENGTH);
    n->data.is_pred.expr = expr;
    return n;
}

AstNode *ast_bit_length(AstNode *expr) {
    AstNode *n = alloc_node(AST_BIT_LENGTH);
    n->data.is_pred.expr = expr;
    return n;
}

AstNode *ast_cardinality(AstNode *expr) {
    AstNode *n = alloc_node(AST_CARDINALITY);
    n->data.is_pred.expr = expr;
    return n;
}

AstNode *ast_mod_func(AstNode *dividend, AstNode *divisor) {
    AstNode *n = alloc_node(AST_MOD_FUNC);
    n->data.mod_func.dividend = dividend;
    n->data.mod_func.divisor = divisor;
    return n;
}

AstNode *ast_overlay(AstNode *str, AstNode *placement, AstNode *start, AstNode *length) {
    AstNode *n = alloc_node(AST_OVERLAY);
    n->data.overlay.str = str;
    n->data.overlay.placement = placement;
    n->data.overlay.start = start;
    n->data.overlay.length = length;
    return n;
}

AstNode *ast_convert(AstNode *expr, const char *conversion_name) {
    AstNode *n = alloc_node(AST_CONVERT);
    n->data.convert_func.expr = expr;
    n->data.convert_func.conversion_name = conversion_name ? dup_str(conversion_name) : NULL;
    return n;
}

AstNode *ast_translate(AstNode *expr, const char *translation_name) {
    AstNode *n = alloc_node(AST_TRANSLATE);
    n->data.translate_func.expr = expr;
    n->data.translate_func.translation_name = translation_name ? dup_str(translation_name) : NULL;
    return n;
}

AstNode *ast_collate(AstNode *expr, const char *collation_name) {
    AstNode *n = alloc_node(AST_COLLATE);
    n->data.collate_expr.expr = expr;
    n->data.collate_expr.collation_name = collation_name ? dup_str(collation_name) : NULL;
    return n;
}

AstNode *ast_at_time_zone(AstNode *expr, AstNode *time_zone) {
    AstNode *n = alloc_node(AST_AT_TIME_ZONE);
    n->data.at_time_zone.expr = expr;
    n->data.at_time_zone.time_zone = time_zone;
    return n;
}

AstNode *ast_at_local(AstNode *expr) {
    AstNode *n = alloc_node(AST_AT_LOCAL);
    n->data.at_local.expr = expr;
    return n;
}

/* ========== Subquery Constructors ========== */

AstNode *ast_subquery(AstNode *query) {
    AstNode *n = alloc_node(AST_SUBQUERY);
    n->data.subquery.query = query;
    return n;
}

AstNode *ast_scalar_subquery(AstNode *query) {
    AstNode *n = alloc_node(AST_SCALAR_SUBQUERY);
    n->data.subquery.query = query;
    return n;
}

/* ========== Query Constructors ========== */

AstNode *ast_query(AstNode *with_clause, AstNode *body, AstNode *order_by) {
    AstNode *n = alloc_node(AST_QUERY);
    n->data.query.with_clause = with_clause;
    n->data.query.body = body;
    n->data.query.order_by = order_by;
    return n;
}

AstNode *ast_select(bool is_distinct, bool is_all, AstList *items, AstList *into_targets, AstNode *from, AstNode *where, AstNode *group_by, AstNode *having, AstList *window_defs) {
    AstNode *n = alloc_node(AST_SELECT);
    n->data.select_stmt.is_distinct = is_distinct;
    n->data.select_stmt.is_all = is_all;
    n->data.select_stmt.items = items ? items : ast_list_new();
    n->data.select_stmt.into_targets = into_targets;
    n->data.select_stmt.from = from;
    n->data.select_stmt.where = where;
    n->data.select_stmt.group_by = group_by;
    n->data.select_stmt.having = having;
    n->data.select_stmt.window_defs = window_defs;
    return n;
}

AstNode *ast_select_item(AstNode *expr, const char *alias) {
    AstNode *n = alloc_node(AST_SELECT_ITEM);
    n->data.select_item.expr = expr;
    n->data.select_item.alias = dup_str(alias);
    return n;
}

AstNode *ast_from(AstList *tables) {
    AstNode *n = alloc_node(AST_FROM);
    n->data.from_clause.tables = tables ? tables : ast_list_new();
    return n;
}

AstNode *ast_table_ref(AstNode *table, const char *alias, AstList *column_aliases, bool is_only) {
    AstNode *n = alloc_node(AST_TABLE_REF);
    n->data.table_ref.table = table;
    n->data.table_ref.alias = dup_str(alias);
    n->data.table_ref.column_aliases = column_aliases;
    n->data.table_ref.is_only = is_only;
    return n;
}

AstNode *ast_derived_table(AstNode *subquery, const char *alias, AstList *column_aliases) {
    AstNode *n = alloc_node(AST_DERIVED_TABLE);
    n->data.derived_table.subquery = subquery;
    n->data.derived_table.alias = dup_str(alias);
    n->data.derived_table.column_aliases = column_aliases;
    return n;
}

AstNode *ast_lateral(AstNode *subquery) {
    AstNode *n = alloc_node(AST_LATERAL);
    n->data.lateral.subquery = subquery;
    return n;
}

AstNode *ast_join(JoinType join_type, AstNode *left, AstNode *right, AstNode *condition) {
    AstNode *n = alloc_node(AST_JOIN);
    n->data.join.join_type = join_type;
    n->data.join.left = left;
    n->data.join.right = right;
    n->data.join.condition = condition;
    return n;
}

AstNode *ast_join_using(AstList *columns) {
    AstNode *n = alloc_node(AST_JOIN_USING);
    n->data.join_using.columns = columns ? columns : ast_list_new();
    return n;
}

AstNode *ast_join_on(AstNode *condition) {
    AstNode *n = alloc_node(AST_JOIN_ON);
    n->data.where_clause.condition = condition;
    return n;
}

AstNode *ast_where(AstNode *condition) {
    AstNode *n = alloc_node(AST_WHERE);
    n->data.where_clause.condition = condition;
    return n;
}

AstNode *ast_group_by(AstList *items) {
    AstNode *n = alloc_node(AST_GROUP_BY);
    n->data.group_by.items = items ? items : ast_list_new();
    return n;
}

AstNode *ast_grouping_elem(GroupingType type, AstList *columns) {
    AstNode *n = alloc_node(AST_GROUPING_ELEM);
    n->data.grouping_elem.type = type;
    n->data.grouping_elem.columns = columns;
    return n;
}

AstNode *ast_having(AstNode *condition) {
    AstNode *n = alloc_node(AST_HAVING);
    n->data.having_clause.condition = condition;
    return n;
}

AstNode *ast_order_by(AstList *specs) {
    AstNode *n = alloc_node(AST_ORDER_BY);
    n->data.order_by.specs = specs ? specs : ast_list_new();
    return n;
}

AstNode *ast_sort_spec(AstNode *expr, bool is_desc, bool nulls_first, bool nulls_last) {
    AstNode *n = alloc_node(AST_SORT_SPEC);
    n->data.sort_spec.expr = expr;
    n->data.sort_spec.is_desc = is_desc;
    n->data.sort_spec.nulls_first = nulls_first;
    n->data.sort_spec.nulls_last = nulls_last;
    return n;
}

AstNode *ast_with(bool is_recursive, AstList *ctes) {
    AstNode *n = alloc_node(AST_WITH);
    n->data.with_clause.is_recursive = is_recursive;
    n->data.with_clause.ctes = ctes ? ctes : ast_list_new();
    return n;
}

AstNode *ast_cte(const char *name, AstList *column_names, AstNode *query) {
    AstNode *n = alloc_node(AST_CTE);
    n->data.cte.name = dup_str(name);
    n->data.cte.column_names = column_names;
    n->data.cte.query = query;
    n->data.cte.search_clause = NULL;
    n->data.cte.cycle_clause = NULL;
    return n;
}

AstNode *ast_cte_full(const char *name, AstList *column_names, AstNode *query, AstNode *search_clause, AstNode *cycle_clause) {
    AstNode *n = alloc_node(AST_CTE);
    n->data.cte.name = dup_str(name);
    n->data.cte.column_names = column_names;
    n->data.cte.query = query;
    n->data.cte.search_clause = search_clause;
    n->data.cte.cycle_clause = cycle_clause;
    return n;
}

AstNode *ast_search_clause(const char *order, AstList *sort_list, const char *seq_col) {
    AstNode *n = alloc_node(AST_SEARCH_CLAUSE);
    n->data.search_clause.order = dup_str(order);
    n->data.search_clause.sort_list = sort_list;
    n->data.search_clause.seq_col = dup_str(seq_col);
    return n;
}

AstNode *ast_cycle_clause(AstList *columns, const char *mark_col, AstNode *mark_val, AstNode *default_val, const char *path_col) {
    AstNode *n = alloc_node(AST_CYCLE_CLAUSE);
    n->data.cycle_clause.columns = columns;
    n->data.cycle_clause.mark_col = dup_str(mark_col);
    n->data.cycle_clause.mark_val = mark_val;
    n->data.cycle_clause.default_val = default_val;
    n->data.cycle_clause.path_col = dup_str(path_col);
    return n;
}

AstNode *ast_set_op(SetOpType op_type, bool is_all, bool is_corresponding, AstList *corresponding_columns, AstNode *left, AstNode *right) {
    AstNode *n = alloc_node(AST_SET_OP);
    n->data.set_op.op_type = op_type;
    n->data.set_op.is_all = is_all;
    n->data.set_op.is_corresponding = is_corresponding;
    n->data.set_op.corresponding_columns = corresponding_columns;
    n->data.set_op.left = left;
    n->data.set_op.right = right;
    return n;
}

AstNode *ast_values(AstList *rows) {
    AstNode *n = alloc_node(AST_VALUES);
    n->data.values.rows = rows ? rows : ast_list_new();
    return n;
}

AstNode *ast_row(AstList *exprs) {
    AstNode *n = alloc_node(AST_ROW);
    n->data.row.exprs = exprs ? exprs : ast_list_new();
    return n;
}

/* ========== DML Constructors ========== */

AstNode *ast_insert(AstNode *table, AstList *columns, AstNode *source) {
    AstNode *n = alloc_node(AST_INSERT);
    n->data.insert_stmt.table = table;
    n->data.insert_stmt.columns = columns;
    n->data.insert_stmt.source = source;
    return n;
}

AstNode *ast_update(AstNode *table, const char *alias, AstList *set_clauses,
                    AstNode *where, const char *cursor_name, bool is_only) {
    AstNode *n = alloc_node(AST_UPDATE);
    n->data.update_stmt.table = table;
    n->data.update_stmt.alias = dup_str(alias);
    n->data.update_stmt.set_clauses = set_clauses ? set_clauses : ast_list_new();
    n->data.update_stmt.where = where;
    n->data.update_stmt.cursor_name = dup_str(cursor_name);
    n->data.update_stmt.is_only = is_only;
    return n;
}

AstNode *ast_set_clause(AstNode *column, AstNode *value) {
    AstNode *n = alloc_node(AST_SET_CLAUSE);
    n->data.set_clause.column = column;
    n->data.set_clause.value = value;
    return n;
}

AstNode *ast_delete(AstNode *table, const char *alias, AstNode *where,
                    const char *cursor_name, bool is_only) {
    AstNode *n = alloc_node(AST_DELETE);
    n->data.delete_stmt.table = table;
    n->data.delete_stmt.alias = dup_str(alias);
    n->data.delete_stmt.where = where;
    n->data.delete_stmt.cursor_name = dup_str(cursor_name);
    n->data.delete_stmt.is_only = is_only;
    return n;
}

AstNode *ast_default_values(void) {
    return alloc_node(AST_DEFAULT_VALUES);
}

/* ========== DDL Constructors ========== */

AstNode *ast_create_table(AstNode *name, AstList *elements, bool is_temp, bool is_global) {
    AstNode *n = alloc_node(AST_CREATE_TABLE);
    n->data.create_table.name = name;
    n->data.create_table.elements = elements ? elements : ast_list_new();
    n->data.create_table.is_temp = is_temp;
    n->data.create_table.is_global = is_global;
    return n;
}

AstNode *ast_column_def(const char *name, AstNode *data_type, AstList *constraints) {
    AstNode *n = alloc_node(AST_COLUMN_DEF);
    n->data.column_def.name = dup_str(name);
    n->data.column_def.data_type = data_type;
    n->data.column_def.constraints = constraints;
    return n;
}

AstNode *ast_data_type(DataTypeKind type_kind, int precision, int scale, bool with_tz, AstNode *interval_qual) {
    AstNode *n = alloc_node(AST_DATA_TYPE);
    n->data.data_type.type_kind = type_kind;
    n->data.data_type.precision = precision;
    n->data.data_type.scale = scale;
    n->data.data_type.with_tz = with_tz;
    n->data.data_type.interval_qual = interval_qual;
    n->data.data_type.element_type = NULL;
    n->data.data_type.array_size = 0;
    return n;
}

AstNode *ast_data_type_array(AstNode *element_type, int array_size) {
    AstNode *n = alloc_node(AST_DATA_TYPE);
    n->data.data_type.type_kind = DT_ARRAY;
    n->data.data_type.element_type = element_type;
    n->data.data_type.array_size = array_size;
    return n;
}

AstNode *ast_interval_qual(IntervalField start_field, IntervalField end_field, int precision, int frac_precision) {
    AstNode *n = alloc_node(AST_INTERVAL_QUAL);
    n->data.interval_qual.start_field = start_field;
    n->data.interval_qual.end_field = end_field;
    n->data.interval_qual.precision = precision;
    n->data.interval_qual.frac_precision = frac_precision;
    return n;
}

AstNode *ast_not_null_constraint(void) {
    return alloc_node(AST_NOT_NULL_CONSTRAINT);
}

AstNode *ast_default_clause(AstNode *value) {
    AstNode *n = alloc_node(AST_DEFAULT_CLAUSE);
    n->data.default_clause.value = value;
    return n;
}

AstNode *ast_primary_key(AstList *columns, const char *constraint_name, Deferrability deferrability) {
    AstNode *n = alloc_node(AST_PRIMARY_KEY);
    n->data.pk_constraint.columns = columns;
    n->data.pk_constraint.constraint_name = dup_str(constraint_name);
    n->data.pk_constraint.deferrability = deferrability;
    return n;
}

AstNode *ast_unique_constraint(AstList *columns, const char *constraint_name, Deferrability deferrability) {
    AstNode *n = alloc_node(AST_UNIQUE_CONSTRAINT);
    n->data.pk_constraint.columns = columns;
    n->data.pk_constraint.constraint_name = dup_str(constraint_name);
    n->data.pk_constraint.deferrability = deferrability;
    return n;
}

AstNode *ast_foreign_key(AstList *columns, AstNode *ref_table, AstList *ref_columns, MatchType match_type, RefAction on_delete, RefAction on_update, const char *constraint_name, Deferrability deferrability) {
    AstNode *n = alloc_node(AST_FOREIGN_KEY);
    n->data.fk_constraint.columns = columns;
    n->data.fk_constraint.ref_table = ref_table;
    n->data.fk_constraint.ref_columns = ref_columns;
    n->data.fk_constraint.match_type = match_type;
    n->data.fk_constraint.on_delete = on_delete;
    n->data.fk_constraint.on_update = on_update;
    n->data.fk_constraint.constraint_name = dup_str(constraint_name);
    n->data.fk_constraint.deferrability = deferrability;
    return n;
}

AstNode *ast_references(AstNode *ref_table, AstList *ref_columns, MatchType match_type, RefAction on_delete, RefAction on_update, Deferrability deferrability) {
    AstNode *n = alloc_node(AST_REFERENCES);
    n->data.fk_constraint.columns = NULL;
    n->data.fk_constraint.ref_table = ref_table;
    n->data.fk_constraint.ref_columns = ref_columns;
    n->data.fk_constraint.match_type = match_type;
    n->data.fk_constraint.on_delete = on_delete;
    n->data.fk_constraint.on_update = on_update;
    n->data.fk_constraint.constraint_name = NULL;
    n->data.fk_constraint.deferrability = deferrability;
    return n;
}

AstNode *ast_check_constraint(AstNode *condition, const char *constraint_name, Deferrability deferrability) {
    AstNode *n = alloc_node(AST_CHECK_CONSTRAINT);
    n->data.check_constraint.condition = condition;
    n->data.check_constraint.constraint_name = dup_str(constraint_name);
    n->data.check_constraint.deferrability = deferrability;
    return n;
}

AstNode *ast_table_constraint(const char *name, AstNode *constraint) {
    AstNode *n = alloc_node(AST_TABLE_CONSTRAINT);
    n->data.table_constraint.constraint_name = dup_str(name);
    n->data.table_constraint.constraint = constraint;
    return n;
}

AstNode *ast_create_view(AstNode *name, AstList *columns, AstNode *query, bool with_check, bool is_recursive) {
    AstNode *n = alloc_node(AST_CREATE_VIEW);
    n->data.create_view.name = name;
    n->data.create_view.columns = columns;
    n->data.create_view.query = query;
    n->data.create_view.with_check = with_check;
    n->data.create_view.is_recursive = is_recursive;
    return n;
}

AstNode *ast_drop_table(AstNode *name, bool if_exists, bool cascade) {
    AstNode *n = alloc_node(AST_DROP_TABLE);
    n->data.drop_stmt.name = name;
    n->data.drop_stmt.if_exists = if_exists;
    n->data.drop_stmt.cascade = cascade;
    return n;
}

AstNode *ast_drop_view(AstNode *name, bool if_exists, bool cascade) {
    AstNode *n = alloc_node(AST_DROP_VIEW);
    n->data.drop_stmt.name = name;
    n->data.drop_stmt.if_exists = if_exists;
    n->data.drop_stmt.cascade = cascade;
    return n;
}

AstNode *ast_create_index(const char *name, AstNode *table, AstList *columns, bool is_unique) {
    AstNode *n = alloc_node(AST_CREATE_INDEX);
    n->data.create_index.name = dup_str(name);
    n->data.create_index.table = table;
    n->data.create_index.columns = columns;
    n->data.create_index.is_unique = is_unique;
    return n;
}

AstNode *ast_drop_index(const char *name, bool if_exists) {
    AstNode *n = alloc_node(AST_DROP_INDEX);
    n->data.drop_stmt.name = ast_ident(name);
    n->data.drop_stmt.if_exists = if_exists;
    n->data.drop_stmt.cascade = false;
    return n;
}

/* ========== ALTER TABLE Constructors ========== */

AstNode *ast_alter_table(AstNode *table, AstList *actions) {
    AstNode *n = alloc_node(AST_ALTER_TABLE);
    n->data.alter_table.table = table;
    n->data.alter_table.actions = actions;
    return n;
}

AstNode *ast_alter_action(const char *action_type, AstNode *target, AstNode *value) {
    AstNode *n = alloc_node(AST_ALTER_ACTION);
    n->data.alter_action.action_type = action_type;
    n->data.alter_action.target = target;
    n->data.alter_action.value = value;
    return n;
}

/* ========== Schema Constructors ========== */

AstNode *ast_create_schema(const char *name, const char *authorization) {
    AstNode *n = alloc_node(AST_CREATE_SCHEMA);
    n->data.create_schema.name = name ? dup_str(name) : NULL;
    n->data.create_schema.authorization = authorization ? dup_str(authorization) : NULL;
    return n;
}

AstNode *ast_drop_schema(const char *name, bool cascade) {
    AstNode *n = alloc_node(AST_DROP_SCHEMA);
    n->data.drop_schema.name = dup_str(name);
    n->data.drop_schema.cascade = cascade;
    return n;
}

/* ========== Domain Constructors ========== */

AstNode *ast_create_domain(const char *name, AstNode *data_type, AstNode *default_val, AstNode *check) {
    AstNode *n = alloc_node(AST_CREATE_DOMAIN);
    n->data.create_domain.name = dup_str(name);
    n->data.create_domain.data_type = data_type;
    n->data.create_domain.default_val = default_val;
    n->data.create_domain.check = check;
    return n;
}

AstNode *ast_alter_domain(const char *name, const char *action_type, AstNode *value) {
    AstNode *n = alloc_node(AST_ALTER_DOMAIN);
    n->data.alter_domain.name = dup_str(name);
    n->data.alter_domain.action_type = action_type;
    n->data.alter_domain.value = value;
    return n;
}

AstNode *ast_drop_domain(const char *name, bool cascade) {
    AstNode *n = alloc_node(AST_DROP_DOMAIN);
    n->data.drop_domain.name = dup_str(name);
    n->data.drop_domain.cascade = cascade;
    return n;
}

/* ========== Character Set, Collation, Translation Constructors ========== */

AstNode *ast_create_charset(const char *name, const char *source_charset, const char *collation) {
    AstNode *n = alloc_node(AST_CREATE_CHARSET);
    n->data.create_charset.name = name ? dup_str(name) : NULL;
    n->data.create_charset.source_charset = source_charset ? dup_str(source_charset) : NULL;
    n->data.create_charset.collation = collation ? dup_str(collation) : NULL;
    return n;
}

AstNode *ast_drop_charset(const char *name, bool cascade) {
    AstNode *n = alloc_node(AST_DROP_CHARSET);
    n->data.drop_charset.name = name ? dup_str(name) : NULL;
    n->data.drop_charset.cascade = cascade;
    return n;
}

AstNode *ast_create_collation(const char *name, const char *for_charset, const char *from_collation, bool pad_space) {
    AstNode *n = alloc_node(AST_CREATE_COLLATION);
    n->data.create_collation.name = name ? dup_str(name) : NULL;
    n->data.create_collation.for_charset = for_charset ? dup_str(for_charset) : NULL;
    n->data.create_collation.from_collation = from_collation ? dup_str(from_collation) : NULL;
    n->data.create_collation.pad_space = pad_space;
    return n;
}

AstNode *ast_drop_collation(const char *name, bool cascade) {
    AstNode *n = alloc_node(AST_DROP_COLLATION);
    n->data.drop_collation.name = name ? dup_str(name) : NULL;
    n->data.drop_collation.cascade = cascade;
    return n;
}

AstNode *ast_create_translation(const char *name, const char *source_charset, const char *target_charset, const char *from_translation) {
    AstNode *n = alloc_node(AST_CREATE_TRANSLATION);
    n->data.create_translation.name = name ? dup_str(name) : NULL;
    n->data.create_translation.source_charset = source_charset ? dup_str(source_charset) : NULL;
    n->data.create_translation.target_charset = target_charset ? dup_str(target_charset) : NULL;
    n->data.create_translation.from_translation = from_translation ? dup_str(from_translation) : NULL;
    return n;
}

AstNode *ast_drop_translation(const char *name, bool cascade) {
    AstNode *n = alloc_node(AST_DROP_TRANSLATION);
    n->data.drop_translation.name = name ? dup_str(name) : NULL;
    n->data.drop_translation.cascade = cascade;
    return n;
}

/* ========== User-Defined Type Constructors ========== */

AstNode *ast_create_type(AstNode *name, AstNode *under_type, AstList *attributes,
                         bool is_instantiable, bool is_final) {
    AstNode *n = alloc_node(AST_CREATE_TYPE);
    n->data.create_type.name = name;
    n->data.create_type.under_type = under_type;
    n->data.create_type.attributes = attributes ? attributes : ast_list_new();
    n->data.create_type.is_instantiable = is_instantiable;
    n->data.create_type.is_final = is_final;
    return n;
}

AstNode *ast_attribute_def(const char *name, AstNode *data_type) {
    AstNode *n = alloc_node(AST_ATTRIBUTE_DEF);
    n->data.attribute_def.name = dup_str(name);
    n->data.attribute_def.data_type = data_type;
    return n;
}

AstNode *ast_alter_type_add(AstNode *type_name, AstNode *attr_def) {
    AstNode *n = alloc_node(AST_ALTER_TYPE);
    n->data.alter_type.type_name = type_name;
    n->data.alter_type.action = "ADD ATTRIBUTE";
    n->data.alter_type.attr_name = NULL;
    n->data.alter_type.attr_def = attr_def;
    n->data.alter_type.cascade = false;
    return n;
}

AstNode *ast_alter_type_drop(AstNode *type_name, const char *attr_name, bool cascade) {
    AstNode *n = alloc_node(AST_ALTER_TYPE);
    n->data.alter_type.type_name = type_name;
    n->data.alter_type.action = "DROP ATTRIBUTE";
    n->data.alter_type.attr_name = dup_str(attr_name);
    n->data.alter_type.attr_def = NULL;
    n->data.alter_type.cascade = cascade;
    return n;
}

AstNode *ast_drop_type(AstNode *name, bool cascade) {
    AstNode *n = alloc_node(AST_DROP_TYPE);
    n->data.drop_type.name = name;
    n->data.drop_type.cascade = cascade;
    return n;
}

AstNode *ast_create_cast(AstNode *source_type, AstNode *target_type, AstNode *function_name, bool as_assignment) {
    AstNode *n = alloc_node(AST_CREATE_CAST);
    n->data.create_cast.source_type = source_type;
    n->data.create_cast.target_type = target_type;
    n->data.create_cast.function_name = function_name;
    n->data.create_cast.as_assignment = as_assignment;
    return n;
}

AstNode *ast_drop_cast(AstNode *source_type, AstNode *target_type, bool cascade) {
    AstNode *n = alloc_node(AST_DROP_CAST);
    n->data.drop_cast.source_type = source_type;
    n->data.drop_cast.target_type = target_type;
    n->data.drop_cast.cascade = cascade;
    return n;
}

/* ========== Assertion Constructors ========== */

AstNode *ast_create_assertion(AstNode *name, AstNode *check_expr) {
    AstNode *n = alloc_node(AST_CREATE_ASSERTION);
    n->data.create_assertion.name = name;
    n->data.create_assertion.check_expr = check_expr;
    return n;
}

AstNode *ast_drop_assertion(AstNode *name, bool cascade) {
    AstNode *n = alloc_node(AST_DROP_ASSERTION);
    n->data.drop_assertion.name = name;
    n->data.drop_assertion.cascade = cascade;
    return n;
}

/* ========== MATCH Predicate Constructor ========== */

AstNode *ast_match_pred(AstNode *row_expr, AstNode *subquery, bool is_unique, MatchType match_type) {
    AstNode *n = alloc_node(AST_MATCH_PRED);
    n->data.match_pred.row_expr = row_expr;
    n->data.match_pred.subquery = subquery;
    n->data.match_pred.is_unique = is_unique;
    n->data.match_pred.match_type = match_type;
    return n;
}

/* ========== GET DIAGNOSTICS Constructors ========== */

AstNode *ast_get_diagnostics(bool is_exception, AstNode *exception_number, AstList *items) {
    AstNode *n = alloc_node(AST_GET_DIAGNOSTICS);
    n->data.get_diagnostics.is_exception = is_exception;
    n->data.get_diagnostics.exception_number = exception_number;
    n->data.get_diagnostics.items = items;
    return n;
}

AstNode *ast_diagnostics_item(const char *target_var, const char *item_name) {
    AstNode *n = alloc_node(AST_DIAGNOSTICS_ITEM);
    n->data.diagnostics_item.target_var = dup_str(target_var);
    n->data.diagnostics_item.item_name = dup_str(item_name);
    return n;
}

/* ========== Cursor Constructors ========== */

AstNode *ast_declare_cursor(const char *name, AstNode *query, bool is_scroll, bool is_insensitive, bool with_hold) {
    AstNode *n = alloc_node(AST_DECLARE_CURSOR);
    n->data.declare_cursor.name = dup_str(name);
    n->data.declare_cursor.query = query;
    n->data.declare_cursor.is_scroll = is_scroll;
    n->data.declare_cursor.is_insensitive = is_insensitive;
    n->data.declare_cursor.with_hold = with_hold;
    return n;
}

AstNode *ast_allocate_cursor(const char *name, const char *stmt_name, bool is_scroll, bool is_insensitive) {
    AstNode *n = alloc_node(AST_ALLOCATE_CURSOR);
    n->data.allocate_cursor.name = dup_str(name);
    n->data.allocate_cursor.stmt_name = dup_str(stmt_name);
    n->data.allocate_cursor.is_scroll = is_scroll;
    n->data.allocate_cursor.is_insensitive = is_insensitive;
    return n;
}

AstNode *ast_open_cursor(const char *name) {
    AstNode *n = alloc_node(AST_OPEN_CURSOR);
    n->data.open_cursor.name = dup_str(name);
    return n;
}

AstNode *ast_fetch(const char *cursor_name, const char *orientation, AstNode *offset, AstList *targets) {
    AstNode *n = alloc_node(AST_FETCH);
    n->data.fetch.cursor_name = dup_str(cursor_name);
    n->data.fetch.orientation = orientation;
    n->data.fetch.offset = offset;
    n->data.fetch.targets = targets;
    return n;
}

AstNode *ast_close_cursor(const char *name) {
    AstNode *n = alloc_node(AST_CLOSE_CURSOR);
    n->data.close_cursor.name = dup_str(name);
    return n;
}

/* ========== GRANT/REVOKE Constructors ========== */

AstNode *ast_grant(AstList *privileges, AstNode *object_type, AstNode *object_name, AstList *grantees, bool with_grant_option) {
    AstNode *n = alloc_node(AST_GRANT);
    n->data.grant.privileges = privileges;
    n->data.grant.object_type = object_type;
    n->data.grant.object_name = object_name;
    n->data.grant.grantees = grantees;
    n->data.grant.with_grant_option = with_grant_option;
    return n;
}

AstNode *ast_revoke(bool grant_option_for, AstList *privileges, AstNode *object_type, AstNode *object_name, AstList *grantees, bool cascade) {
    AstNode *n = alloc_node(AST_REVOKE);
    n->data.revoke.grant_option_for = grant_option_for;
    n->data.revoke.privileges = privileges;
    n->data.revoke.object_type = object_type;
    n->data.revoke.object_name = object_name;
    n->data.revoke.grantees = grantees;
    n->data.revoke.cascade = cascade;
    return n;
}

AstNode *ast_privilege(const char *priv_type, AstList *columns) {
    AstNode *n = alloc_node(AST_PRIVILEGE);
    n->data.privilege.priv_type = priv_type;
    n->data.privilege.columns = columns;
    return n;
}

AstNode *ast_create_role(const char *name, bool with_admin) {
    AstNode *n = alloc_node(AST_CREATE_ROLE);
    n->data.create_role.name = dup_str(name);
    n->data.create_role.with_admin = with_admin;
    return n;
}

AstNode *ast_drop_role(const char *name) {
    AstNode *n = alloc_node(AST_DROP_ROLE);
    n->data.drop_role.name = dup_str(name);
    return n;
}

/* ========== Trigger Constructors ========== */

AstNode *ast_create_trigger(const char *name, const char *timing, const char *event,
                            AstNode *table, AstList *update_columns, AstList *referencing,
                            bool for_each_row, AstNode *when_condition, AstNode *action) {
    AstNode *n = alloc_node(AST_CREATE_TRIGGER);
    n->data.create_trigger.name = dup_str(name);
    n->data.create_trigger.timing = timing;
    n->data.create_trigger.event = event;
    n->data.create_trigger.table = table;
    n->data.create_trigger.update_columns = update_columns;
    n->data.create_trigger.referencing = referencing;
    n->data.create_trigger.for_each_row = for_each_row;
    n->data.create_trigger.when_condition = when_condition;
    n->data.create_trigger.action = action;
    return n;
}

AstNode *ast_drop_trigger(const char *name) {
    AstNode *n = alloc_node(AST_DROP_TRIGGER);
    n->data.drop_trigger.name = dup_str(name);
    return n;
}

/* ========== Procedure/Function Constructors ========== */

AstNode *ast_create_procedure(const char *name, AstList *params, AstList *characteristics, AstNode *body) {
    AstNode *n = alloc_node(AST_CREATE_PROCEDURE);
    n->data.create_procedure.name = dup_str(name);
    n->data.create_procedure.params = params;
    n->data.create_procedure.characteristics = characteristics;
    n->data.create_procedure.body = body;
    return n;
}

AstNode *ast_create_function(const char *name, AstList *params, AstNode *return_type, AstList *characteristics, AstNode *body) {
    AstNode *n = alloc_node(AST_CREATE_FUNCTION);
    n->data.create_function.name = dup_str(name);
    n->data.create_function.params = params;
    n->data.create_function.return_type = return_type;
    n->data.create_function.characteristics = characteristics;
    n->data.create_function.body = body;
    return n;
}

AstNode *ast_drop_procedure(const char *name, bool cascade) {
    AstNode *n = alloc_node(AST_DROP_PROCEDURE);
    n->data.drop_procedure.name = dup_str(name);
    n->data.drop_procedure.cascade = cascade;
    return n;
}

AstNode *ast_drop_function(const char *name, bool cascade) {
    AstNode *n = alloc_node(AST_DROP_FUNCTION);
    n->data.drop_function.name = dup_str(name);
    n->data.drop_function.cascade = cascade;
    return n;
}

AstNode *ast_alter_routine(const char *name, AstList *characteristics, bool has_restrict) {
    AstNode *n = alloc_node(AST_ALTER_ROUTINE);
    n->data.alter_routine.name = name ? dup_str(name) : NULL;
    n->data.alter_routine.characteristics = characteristics;
    n->data.alter_routine.has_restrict = has_restrict;
    return n;
}

AstNode *ast_create_ordering(const char *type_name, const char *ordering_type, const char *order_by, const char *routine_name) {
    AstNode *n = alloc_node(AST_CREATE_ORDERING);
    n->data.create_ordering.type_name = type_name ? dup_str(type_name) : NULL;
    n->data.create_ordering.ordering_type = ordering_type ? dup_str(ordering_type) : NULL;
    n->data.create_ordering.order_by = order_by ? dup_str(order_by) : NULL;
    n->data.create_ordering.routine_name = routine_name ? dup_str(routine_name) : NULL;
    return n;
}

AstNode *ast_drop_ordering(const char *type_name, bool cascade) {
    AstNode *n = alloc_node(AST_DROP_ORDERING);
    n->data.drop_ordering.type_name = type_name ? dup_str(type_name) : NULL;
    n->data.drop_ordering.cascade = cascade;
    return n;
}

AstNode *ast_row_type(AstList *fields) {
    AstNode *n = alloc_node(AST_ROW_TYPE_DEF);
    n->data.row_type.fields = fields;
    return n;
}

AstNode *ast_ref_type(const char *ref_type, const char *scope_table) {
    AstNode *n = alloc_node(AST_REF_TYPE);
    n->data.ref_type.ref_type = ref_type ? dup_str(ref_type) : NULL;
    n->data.ref_type.scope_table = scope_table ? dup_str(scope_table) : NULL;
    return n;
}

AstNode *ast_deref(AstNode *expr) {
    AstNode *n = alloc_node(AST_DEREF);
    n->data.deref_func.expr = expr;
    return n;
}

AstNode *ast_array_subscript(AstNode *array, AstNode *index) {
    AstNode *n = alloc_node(AST_ARRAY_SUBSCRIPT);
    n->data.array_subscript.array = array;
    n->data.array_subscript.index = index;
    return n;
}

AstNode *ast_array_constructor(AstList *elements) {
    AstNode *n = alloc_node(AST_ARRAY_CONSTRUCTOR);
    n->data.array_constructor.elements = elements;
    return n;
}

AstNode *ast_unnest(AstNode *collection, bool with_ordinality) {
    AstNode *n = alloc_node(AST_UNNEST);
    n->data.unnest.collection = collection;
    n->data.unnest.with_ordinality = with_ordinality;
    return n;
}

AstNode *ast_param_decl(const char *mode, const char *name, AstNode *data_type) {
    AstNode *n = alloc_node(AST_PARAM_DECL);
    n->data.param_decl.mode = mode;
    n->data.param_decl.name = dup_str(name);
    n->data.param_decl.data_type = data_type;
    return n;
}

AstNode *ast_call_stmt(AstNode *routine_name, AstList *args) {
    AstNode *n = alloc_node(AST_CALL);
    n->data.call_stmt.routine_name = routine_name;
    n->data.call_stmt.args = args;
    return n;
}

AstNode *ast_return_stmt(AstNode *expr) {
    AstNode *n = alloc_node(AST_RETURN_STMT);
    n->data.return_stmt.expr = expr;
    return n;
}

/* ========== Control Flow Constructors ========== */

AstNode *ast_if_stmt(AstNode *condition, AstNode *then_body, AstList *elseif_clauses, AstNode *else_body) {
    AstNode *n = alloc_node(AST_IF_STMT);
    n->data.if_stmt.condition = condition;
    n->data.if_stmt.then_body = then_body;
    n->data.if_stmt.elseif_clauses = elseif_clauses;
    n->data.if_stmt.else_body = else_body;
    return n;
}

AstNode *ast_elseif_clause(AstNode *condition, AstNode *body) {
    AstNode *n = alloc_node(AST_ELSEIF_CLAUSE);
    n->data.elseif_clause.condition = condition;
    n->data.elseif_clause.body = body;
    return n;
}

AstNode *ast_loop_stmt(const char *label, AstNode *body) {
    AstNode *n = alloc_node(AST_LOOP_STMT);
    n->data.loop_stmt.label = label ? dup_str(label) : NULL;
    n->data.loop_stmt.body = body;
    return n;
}

AstNode *ast_while_stmt(const char *label, AstNode *condition, AstNode *body) {
    AstNode *n = alloc_node(AST_WHILE_STMT);
    n->data.while_stmt.label = label ? dup_str(label) : NULL;
    n->data.while_stmt.condition = condition;
    n->data.while_stmt.body = body;
    return n;
}

AstNode *ast_repeat_stmt(const char *label, AstNode *body, AstNode *condition) {
    AstNode *n = alloc_node(AST_REPEAT_STMT);
    n->data.repeat_stmt.label = label ? dup_str(label) : NULL;
    n->data.repeat_stmt.body = body;
    n->data.repeat_stmt.condition = condition;
    return n;
}

AstNode *ast_leave_stmt(const char *label) {
    AstNode *n = alloc_node(AST_LEAVE_STMT);
    n->data.leave_stmt.label = dup_str(label);
    return n;
}

AstNode *ast_iterate_stmt(const char *label) {
    AstNode *n = alloc_node(AST_ITERATE_STMT);
    n->data.iterate_stmt.label = dup_str(label);
    return n;
}

AstNode *ast_declare_handler(const char *handler_type, AstList *conditions, AstNode *action) {
    AstNode *n = alloc_node(AST_DECLARE_HANDLER);
    n->data.declare_handler.handler_type = handler_type;
    n->data.declare_handler.conditions = conditions;
    n->data.declare_handler.action = action;
    return n;
}

AstNode *ast_signal_stmt(const char *condition_name, const char *sqlstate) {
    AstNode *n = alloc_node(AST_SIGNAL_STMT);
    n->data.signal_stmt.condition_name = condition_name ? dup_str(condition_name) : NULL;
    n->data.signal_stmt.sqlstate = sqlstate ? dup_str(sqlstate) : NULL;
    return n;
}

AstNode *ast_resignal_stmt(const char *condition_name, const char *sqlstate) {
    AstNode *n = alloc_node(AST_RESIGNAL_STMT);
    n->data.resignal_stmt.condition_name = condition_name ? dup_str(condition_name) : NULL;
    n->data.resignal_stmt.sqlstate = sqlstate ? dup_str(sqlstate) : NULL;
    return n;
}

/* ========== Window Function Constructors ========== */

AstNode *ast_window_func(const char *func_name, AstList *args, AstNode *filter, AstNode *window_spec) {
    AstNode *n = alloc_node(AST_WINDOW_FUNC);
    n->data.window_func.func_name = func_name ? dup_str(func_name) : NULL;
    n->data.window_func.args = args;
    n->data.window_func.filter = filter;
    n->data.window_func.window_spec = window_spec;
    return n;
}

AstNode *ast_window_spec(const char *window_name, AstNode *partition, AstNode *order_by, AstNode *frame) {
    AstNode *n = alloc_node(AST_WINDOW_SPEC);
    n->data.window_spec.window_name = window_name ? dup_str(window_name) : NULL;
    n->data.window_spec.partition = partition;
    n->data.window_spec.order_by = order_by;
    n->data.window_spec.frame = frame;
    return n;
}

AstNode *ast_partition_by(AstList *exprs) {
    AstNode *n = alloc_node(AST_PARTITION_BY);
    n->data.partition_by.exprs = exprs;
    return n;
}

AstNode *ast_frame_clause(const char *units, AstNode *start_bound, AstNode *end_bound, const char *exclusion) {
    AstNode *n = alloc_node(AST_FRAME_CLAUSE);
    n->data.frame_clause.units = units;
    n->data.frame_clause.start_bound = start_bound;
    n->data.frame_clause.end_bound = end_bound;
    n->data.frame_clause.exclusion = exclusion;
    return n;
}

AstNode *ast_frame_bound(const char *bound_type, AstNode *offset) {
    AstNode *n = alloc_node(AST_FRAME_BOUND);
    n->data.frame_bound.bound_type = bound_type;
    n->data.frame_bound.offset = offset;
    return n;
}

AstNode *ast_window_def(const char *name, AstNode *window_spec) {
    AstNode *n = alloc_node(AST_WINDOW_DEF);
    n->data.window_def.name = name ? dup_str(name) : NULL;
    n->data.window_def.window_spec = window_spec;
    return n;
}

/* ========== Transaction Constructors ========== */

AstNode *ast_commit(bool and_chain) {
    AstNode *n = alloc_node(AST_COMMIT);
    n->data.commit.and_chain = and_chain;
    return n;
}

AstNode *ast_rollback(bool and_chain, const char *savepoint_name) {
    AstNode *n = alloc_node(AST_ROLLBACK);
    n->data.rollback.and_chain = and_chain;
    n->data.rollback.savepoint_name = dup_str(savepoint_name);
    return n;
}

AstNode *ast_savepoint(const char *name) {
    AstNode *n = alloc_node(AST_SAVEPOINT);
    n->data.savepoint.savepoint_name = dup_str(name);
    return n;
}

AstNode *ast_release_savepoint(const char *name) {
    AstNode *n = alloc_node(AST_RELEASE_SAVEPOINT);
    n->data.savepoint.savepoint_name = dup_str(name);
    return n;
}

AstNode *ast_start_transaction(void) {
    return alloc_node(AST_START_TRANSACTION);
}

/* ========== Session Statement Constructors ========== */

AstNode *ast_set_schema(const char *value) {
    AstNode *n = alloc_node(AST_SET_SCHEMA);
    n->data.set_schema.value = dup_str(value);
    return n;
}

AstNode *ast_set_catalog(const char *value) {
    AstNode *n = alloc_node(AST_SET_CATALOG);
    n->data.set_catalog.value = dup_str(value);
    return n;
}

AstNode *ast_set_role(const char *role_name, bool is_none) {
    AstNode *n = alloc_node(AST_SET_ROLE);
    n->data.set_role.role_name = dup_str(role_name);
    n->data.set_role.is_none = is_none;
    return n;
}

AstNode *ast_set_time_zone(AstNode *interval_expr, bool is_local) {
    AstNode *n = alloc_node(AST_SET_TIME_ZONE);
    n->data.set_time_zone.interval_expr = interval_expr;
    n->data.set_time_zone.is_local = is_local;
    return n;
}

AstNode *ast_set_names(const char *value) {
    AstNode *n = alloc_node(AST_SET_NAMES);
    n->data.set_names.value = dup_str(value);
    return n;
}

AstNode *ast_set_path(const char *value) {
    AstNode *n = alloc_node(AST_SET_PATH);
    n->data.set_path.value = dup_str(value);
    return n;
}

AstNode *ast_set_session_authorization(const char *value) {
    AstNode *n = alloc_node(AST_SET_SESSION_AUTHORIZATION);
    n->data.set_session_auth.value = dup_str(value);
    return n;
}

AstNode *ast_set_constraints(AstList *constraint_names, bool is_all, bool is_deferred) {
    AstNode *n = alloc_node(AST_SET_CONSTRAINTS);
    n->data.set_constraints.constraint_names = constraint_names;
    n->data.set_constraints.is_all = is_all;
    n->data.set_constraints.is_deferred = is_deferred;
    return n;
}

AstNode *ast_set_transaction(bool is_local, bool has_isolation, IsolationLevel iso,
                              bool has_access, TxAccessMode access, AstNode *diag_size) {
    AstNode *n = alloc_node(AST_SET_TRANSACTION);
    n->data.set_transaction.is_local = is_local;
    n->data.set_transaction.has_isolation_level = has_isolation;
    n->data.set_transaction.isolation_level = iso;
    n->data.set_transaction.has_access_mode = has_access;
    n->data.set_transaction.access_mode = access;
    n->data.set_transaction.diagnostics_size = diag_size;
    return n;
}

/* ========== Connection Statement Constructors ========== */

AstNode *ast_connect(const char *server, const char *connection_name, const char *username, bool is_default) {
    AstNode *n = alloc_node(AST_CONNECT);
    n->data.connect_stmt.server = dup_str(server);
    n->data.connect_stmt.connection_name = dup_str(connection_name);
    n->data.connect_stmt.username = dup_str(username);
    n->data.connect_stmt.is_default = is_default;
    return n;
}

AstNode *ast_disconnect(const char *connection_name, bool is_all, bool is_current, bool is_default) {
    AstNode *n = alloc_node(AST_DISCONNECT);
    n->data.disconnect_stmt.connection_name = dup_str(connection_name);
    n->data.disconnect_stmt.is_all = is_all;
    n->data.disconnect_stmt.is_current = is_current;
    n->data.disconnect_stmt.is_default = is_default;
    return n;
}

AstNode *ast_set_connection(const char *connection_name, bool is_default) {
    AstNode *n = alloc_node(AST_SET_CONNECTION);
    n->data.set_connection.connection_name = dup_str(connection_name);
    n->data.set_connection.is_default = is_default;
    return n;
}

/* ========== PSM Statement Constructors ========== */

AstNode *ast_for_stmt(const char *label, const char *loop_var, const char *cursor_name,
                      bool is_insensitive, bool is_sensitive, AstNode *query, AstNode *body) {
    AstNode *n = alloc_node(AST_FOR_STMT);
    n->data.for_stmt.label = dup_str(label);
    n->data.for_stmt.loop_var = dup_str(loop_var);
    n->data.for_stmt.cursor_name = dup_str(cursor_name);
    n->data.for_stmt.is_insensitive = is_insensitive;
    n->data.for_stmt.is_sensitive = is_sensitive;
    n->data.for_stmt.query = query;
    n->data.for_stmt.body = body;
    return n;
}

AstNode *ast_case_stmt(bool is_simple, AstNode *operand, AstList *when_clauses, AstNode *else_body) {
    AstNode *n = alloc_node(AST_CASE_STMT);
    n->data.case_stmt.is_simple = is_simple;
    n->data.case_stmt.operand = operand;
    n->data.case_stmt.when_clauses = when_clauses;
    n->data.case_stmt.else_body = else_body;
    return n;
}

AstNode *ast_declare_var(const char *name, AstNode *data_type,
                         AstNode *default_val) {
    AstNode *n = alloc_node(AST_DECLARE_VAR);
    n->data.declare_var.name = dup_str(name);
    n->data.declare_var.data_type = data_type;
    n->data.declare_var.default_val = default_val;
    return n;
}

AstNode *ast_set_var(const char *name, AstNode *value) {
    AstNode *n = alloc_node(AST_SET_VAR);
    n->data.set_var.name = dup_str(name);
    n->data.set_var.value = value;
    return n;
}

/* ========== Dynamic SQL Constructors ========== */

AstNode *ast_prepare(const char *stmt_name, AstNode *sql_expr) {
    AstNode *n = alloc_node(AST_PREPARE);
    n->data.prepare_stmt.stmt_name = stmt_name ? dup_str(stmt_name) : NULL;
    n->data.prepare_stmt.sql_expr = sql_expr;
    return n;
}

AstNode *ast_execute(const char *stmt_name, AstList *into_targets, AstList *using_sources) {
    AstNode *n = alloc_node(AST_EXECUTE);
    n->data.execute_stmt.stmt_name = stmt_name ? dup_str(stmt_name) : NULL;
    n->data.execute_stmt.into_targets = into_targets;
    n->data.execute_stmt.using_sources = using_sources;
    return n;
}

AstNode *ast_execute_immediate(AstNode *sql_expr, AstList *into_targets, AstList *using_sources) {
    AstNode *n = alloc_node(AST_EXECUTE_IMMEDIATE);
    n->data.execute_immediate.sql_expr = sql_expr;
    n->data.execute_immediate.into_targets = into_targets;
    n->data.execute_immediate.using_sources = using_sources;
    return n;
}

AstNode *ast_deallocate_prepare(const char *stmt_name) {
    AstNode *n = alloc_node(AST_DEALLOCATE_PREPARE);
    n->data.deallocate_prepare.stmt_name = stmt_name ? dup_str(stmt_name) : NULL;
    return n;
}

AstNode *ast_describe(const char *stmt_name, const char *descriptor_name, bool is_input) {
    AstNode *n = alloc_node(AST_DESCRIBE);
    n->data.describe_stmt.stmt_name = stmt_name ? dup_str(stmt_name) : NULL;
    n->data.describe_stmt.descriptor_name = descriptor_name ? dup_str(descriptor_name) : NULL;
    n->data.describe_stmt.is_input = is_input;
    return n;
}

AstNode *ast_allocate_descriptor(const char *descriptor_name, AstNode *max_count) {
    AstNode *n = alloc_node(AST_ALLOCATE_DESCRIPTOR);
    n->data.allocate_descriptor.descriptor_name = descriptor_name ? dup_str(descriptor_name) : NULL;
    n->data.allocate_descriptor.max_count = max_count;
    return n;
}

AstNode *ast_deallocate_descriptor(const char *descriptor_name) {
    AstNode *n = alloc_node(AST_DEALLOCATE_DESCRIPTOR);
    n->data.deallocate_descriptor.descriptor_name = descriptor_name ? dup_str(descriptor_name) : NULL;
    return n;
}

AstNode *ast_set_descriptor(const char *descriptor_name, AstNode *item_number, AstList *assignments) {
    AstNode *n = alloc_node(AST_SET_DESCRIPTOR);
    n->data.set_descriptor.descriptor_name = descriptor_name ? dup_str(descriptor_name) : NULL;
    n->data.set_descriptor.item_number = item_number;
    n->data.set_descriptor.assignments = assignments;
    return n;
}

AstNode *ast_get_descriptor(const char *descriptor_name, AstNode *item_number, AstList *assignments) {
    AstNode *n = alloc_node(AST_GET_DESCRIPTOR);
    n->data.get_descriptor.descriptor_name = descriptor_name ? dup_str(descriptor_name) : NULL;
    n->data.get_descriptor.item_number = item_number;
    n->data.get_descriptor.assignments = assignments;
    return n;
}

/* ========== Top-level Constructors ========== */

AstNode *ast_script(AstList *stmts) {
    AstNode *n = alloc_node(AST_SCRIPT);
    n->data.stmt_list.stmts = stmts ? stmts : ast_list_new();
    return n;
}

AstNode *ast_stmt_list(AstList *stmts) {
    AstNode *n = alloc_node(AST_STMT_LIST);
    n->data.stmt_list.stmts = stmts ? stmts : ast_list_new();
    return n;
}

AstNode *ast_empty_stmt(void) {
    return alloc_node(AST_EMPTY_STMT);
}

/* ========== Debug Helper Functions ========== */

const char *ast_kind_name(AstKind kind) {
    switch (kind) {
    case AST_INT_LIT: return "INT_LIT";
    case AST_DECIMAL_LIT: return "DECIMAL_LIT";
    case AST_STRING_LIT: return "STRING_LIT";
    case AST_BOOL_LIT: return "BOOL_LIT";
    case AST_NULL_LIT: return "NULL_LIT";
    case AST_DATE_LIT: return "DATE_LIT";
    case AST_TIME_LIT: return "TIME_LIT";
    case AST_TIMESTAMP_LIT: return "TIMESTAMP_LIT";
    case AST_INTERVAL_LIT: return "INTERVAL_LIT";
    case AST_BIT_LIT: return "BIT_LIT";
    case AST_HEX_LIT: return "HEX_LIT";
    case AST_PARAM_MARKER: return "PARAM_MARKER";
    case AST_IDENT: return "IDENT";
    case AST_QUALIFIED_NAME: return "QUALIFIED_NAME";
    case AST_COLUMN_REF: return "COLUMN_REF";
    case AST_STAR: return "STAR";
    case AST_QUALIFIED_STAR: return "QUALIFIED_STAR";
    case AST_BINOP: return "BINOP";
    case AST_UNARYOP: return "UNARYOP";
    case AST_BETWEEN: return "BETWEEN";
    case AST_NOT_BETWEEN: return "NOT_BETWEEN";
    case AST_IN_LIST: return "IN_LIST";
    case AST_IN_SUBQUERY: return "IN_SUBQUERY";
    case AST_NOT_IN_LIST: return "NOT_IN_LIST";
    case AST_NOT_IN_SUBQUERY: return "NOT_IN_SUBQUERY";
    case AST_LIKE: return "LIKE";
    case AST_NOT_LIKE: return "NOT_LIKE";
    case AST_SIMILAR_TO: return "SIMILAR_TO";
    case AST_NOT_SIMILAR_TO: return "NOT_SIMILAR_TO";
    case AST_IS_NULL: return "IS_NULL";
    case AST_IS_NOT_NULL: return "IS_NOT_NULL";
    case AST_IS_TRUE: return "IS_TRUE";
    case AST_IS_FALSE: return "IS_FALSE";
    case AST_IS_UNKNOWN: return "IS_UNKNOWN";
    case AST_IS_NOT_TRUE: return "IS_NOT_TRUE";
    case AST_IS_NOT_FALSE: return "IS_NOT_FALSE";
    case AST_IS_NOT_UNKNOWN: return "IS_NOT_UNKNOWN";
    case AST_EXISTS: return "EXISTS";
    case AST_UNIQUE_PRED: return "UNIQUE_PRED";
    case AST_OVERLAPS: return "OVERLAPS";
    case AST_QUANTIFIED_COMP: return "QUANTIFIED_COMP";
    case AST_IS_DISTINCT_FROM: return "IS_DISTINCT_FROM";
    case AST_IS_NOT_DISTINCT_FROM: return "IS_NOT_DISTINCT_FROM";
    case AST_IS_OF: return "IS_OF";
    case AST_IS_NOT_OF: return "IS_NOT_OF";
    case AST_TREAT: return "TREAT";
    case AST_SPECIFICTYPE: return "SPECIFICTYPE";
    case AST_CASE_SIMPLE: return "CASE_SIMPLE";
    case AST_CASE_SEARCHED: return "CASE_SEARCHED";
    case AST_WHEN_CLAUSE: return "WHEN_CLAUSE";
    case AST_FUNC_CALL: return "FUNC_CALL";
    case AST_AGGREGATE: return "AGGREGATE";
    case AST_CAST: return "CAST";
    case AST_COALESCE: return "COALESCE";
    case AST_NULLIF: return "NULLIF";
    case AST_EXTRACT: return "EXTRACT";
    case AST_SUBSTRING: return "SUBSTRING";
    case AST_TRIM: return "TRIM";
    case AST_POSITION: return "POSITION";
    case AST_UPPER: return "UPPER";
    case AST_LOWER: return "LOWER";
    case AST_CHAR_LENGTH: return "CHAR_LENGTH";
    case AST_OCTET_LENGTH: return "OCTET_LENGTH";
    case AST_BIT_LENGTH: return "BIT_LENGTH";
    case AST_CARDINALITY: return "CARDINALITY";
    case AST_MOD_FUNC: return "MOD";
    case AST_OVERLAY: return "OVERLAY";
    case AST_CONVERT: return "CONVERT";
    case AST_TRANSLATE: return "TRANSLATE";
    case AST_COLLATE: return "COLLATE";
    case AST_AT_TIME_ZONE: return "AT_TIME_ZONE";
    case AST_AT_LOCAL: return "AT_LOCAL";
    case AST_SUBQUERY: return "SUBQUERY";
    case AST_SCALAR_SUBQUERY: return "SCALAR_SUBQUERY";
    case AST_QUERY: return "QUERY";
    case AST_SELECT: return "SELECT";
    case AST_SELECT_ITEM: return "SELECT_ITEM";
    case AST_FROM: return "FROM";
    case AST_TABLE_REF: return "TABLE_REF";
    case AST_DERIVED_TABLE: return "DERIVED_TABLE";
    case AST_LATERAL: return "LATERAL";
    case AST_JOIN: return "JOIN";
    case AST_JOIN_USING: return "JOIN_USING";
    case AST_JOIN_ON: return "JOIN_ON";
    case AST_WHERE: return "WHERE";
    case AST_GROUP_BY: return "GROUP_BY";
    case AST_GROUPING_ELEM: return "GROUPING_ELEM";
    case AST_HAVING: return "HAVING";
    case AST_ORDER_BY: return "ORDER_BY";
    case AST_SORT_SPEC: return "SORT_SPEC";
    case AST_WITH: return "WITH";
    case AST_CTE: return "CTE";
    case AST_SEARCH_CLAUSE: return "SEARCH_CLAUSE";
    case AST_CYCLE_CLAUSE: return "CYCLE_CLAUSE";
    case AST_SET_OP: return "SET_OP";
    case AST_VALUES: return "VALUES";
    case AST_ROW: return "ROW";
    case AST_INSERT: return "INSERT";
    case AST_UPDATE: return "UPDATE";
    case AST_DELETE: return "DELETE";
    case AST_SET_CLAUSE: return "SET_CLAUSE";
    case AST_DEFAULT_VALUES: return "DEFAULT_VALUES";
    case AST_CREATE_TABLE: return "CREATE_TABLE";
    case AST_DROP_TABLE: return "DROP_TABLE";
    case AST_ALTER_TABLE: return "ALTER_TABLE";
    case AST_COLUMN_DEF: return "COLUMN_DEF";
    case AST_DATA_TYPE: return "DATA_TYPE";
    case AST_INTERVAL_QUAL: return "INTERVAL_QUAL";
    case AST_NOT_NULL_CONSTRAINT: return "NOT_NULL";
    case AST_DEFAULT_CLAUSE: return "DEFAULT";
    case AST_PRIMARY_KEY: return "PRIMARY_KEY";
    case AST_UNIQUE_CONSTRAINT: return "UNIQUE";
    case AST_FOREIGN_KEY: return "FOREIGN_KEY";
    case AST_REFERENCES: return "REFERENCES";
    case AST_CHECK_CONSTRAINT: return "CHECK";
    case AST_TABLE_CONSTRAINT: return "TABLE_CONSTRAINT";
    case AST_CONSTRAINT_NAME: return "CONSTRAINT_NAME";
    case AST_CREATE_VIEW: return "CREATE_VIEW";
    case AST_DROP_VIEW: return "DROP_VIEW";
    case AST_CREATE_INDEX: return "CREATE_INDEX";
    case AST_DROP_INDEX: return "DROP_INDEX";
    case AST_CREATE_SCHEMA: return "CREATE_SCHEMA";
    case AST_DROP_SCHEMA: return "DROP_SCHEMA";
    case AST_CREATE_DOMAIN: return "CREATE_DOMAIN";
    case AST_ALTER_DOMAIN: return "ALTER_DOMAIN";
    case AST_DROP_DOMAIN: return "DROP_DOMAIN";
    case AST_CREATE_CHARSET: return "CREATE_CHARACTER_SET";
    case AST_DROP_CHARSET: return "DROP_CHARACTER_SET";
    case AST_CREATE_COLLATION: return "CREATE_COLLATION";
    case AST_DROP_COLLATION: return "DROP_COLLATION";
    case AST_CREATE_TRANSLATION: return "CREATE_TRANSLATION";
    case AST_DROP_TRANSLATION: return "DROP_TRANSLATION";
    case AST_CREATE_TYPE: return "CREATE_TYPE";
    case AST_ATTRIBUTE_DEF: return "ATTRIBUTE_DEF";
    case AST_ALTER_TYPE: return "ALTER_TYPE";
    case AST_DROP_TYPE: return "DROP_TYPE";
    case AST_CREATE_CAST: return "CREATE_CAST";
    case AST_DROP_CAST: return "DROP_CAST";
    case AST_CREATE_ASSERTION: return "CREATE_ASSERTION";
    case AST_DROP_ASSERTION: return "DROP_ASSERTION";
    case AST_MATCH_PRED: return "MATCH_PRED";
    case AST_GET_DIAGNOSTICS: return "GET_DIAGNOSTICS";
    case AST_DIAGNOSTICS_ITEM: return "DIAGNOSTICS_ITEM";
    case AST_ALTER_ACTION: return "ALTER_ACTION";
    case AST_DECLARE_CURSOR: return "DECLARE_CURSOR";
    case AST_ALLOCATE_CURSOR: return "ALLOCATE_CURSOR";
    case AST_OPEN_CURSOR: return "OPEN_CURSOR";
    case AST_FETCH: return "FETCH";
    case AST_CLOSE_CURSOR: return "CLOSE_CURSOR";
    case AST_GRANT: return "GRANT";
    case AST_REVOKE: return "REVOKE";
    case AST_PRIVILEGE: return "PRIVILEGE";
    case AST_CREATE_ROLE: return "CREATE_ROLE";
    case AST_DROP_ROLE: return "DROP_ROLE";
    case AST_CREATE_TRIGGER: return "CREATE_TRIGGER";
    case AST_DROP_TRIGGER: return "DROP_TRIGGER";
    case AST_CREATE_PROCEDURE: return "CREATE_PROCEDURE";
    case AST_CREATE_FUNCTION: return "CREATE_FUNCTION";
    case AST_DROP_PROCEDURE: return "DROP_PROCEDURE";
    case AST_DROP_FUNCTION: return "DROP_FUNCTION";
    case AST_ALTER_ROUTINE: return "ALTER_ROUTINE";
    case AST_CREATE_ORDERING: return "CREATE_ORDERING";
    case AST_DROP_ORDERING: return "DROP_ORDERING";
    case AST_ROW_TYPE_DEF: return "ROW_TYPE";
    case AST_REF_TYPE: return "REF_TYPE";
    case AST_DEREF: return "DEREF";
    case AST_ARRAY_SUBSCRIPT: return "ARRAY_SUBSCRIPT";
    case AST_ARRAY_CONSTRUCTOR: return "ARRAY_CONSTRUCTOR";
    case AST_UNNEST: return "UNNEST";
    case AST_PREPARE: return "PREPARE";
    case AST_EXECUTE: return "EXECUTE";
    case AST_EXECUTE_IMMEDIATE: return "EXECUTE_IMMEDIATE";
    case AST_DEALLOCATE_PREPARE: return "DEALLOCATE_PREPARE";
    case AST_DESCRIBE: return "DESCRIBE";
    case AST_ALLOCATE_DESCRIPTOR: return "ALLOCATE_DESCRIPTOR";
    case AST_DEALLOCATE_DESCRIPTOR: return "DEALLOCATE_DESCRIPTOR";
    case AST_SET_DESCRIPTOR: return "SET_DESCRIPTOR";
    case AST_GET_DESCRIPTOR: return "GET_DESCRIPTOR";
    case AST_PARAM_DECL: return "PARAM_DECL";
    case AST_CALL: return "CALL";
    case AST_RETURN_STMT: return "RETURN";
    case AST_IF_STMT: return "IF";
    case AST_ELSEIF_CLAUSE: return "ELSEIF";
    case AST_LOOP_STMT: return "LOOP";
    case AST_WHILE_STMT: return "WHILE";
    case AST_REPEAT_STMT: return "REPEAT";
    case AST_LEAVE_STMT: return "LEAVE";
    case AST_ITERATE_STMT: return "ITERATE";
    case AST_DECLARE_HANDLER: return "DECLARE_HANDLER";
    case AST_SIGNAL_STMT: return "SIGNAL";
    case AST_RESIGNAL_STMT: return "RESIGNAL";
    case AST_WINDOW_FUNC: return "WINDOW_FUNC";
    case AST_WINDOW_SPEC: return "WINDOW_SPEC";
    case AST_PARTITION_BY: return "PARTITION_BY";
    case AST_FRAME_CLAUSE: return "FRAME_CLAUSE";
    case AST_FRAME_BOUND: return "FRAME_BOUND";
    case AST_WINDOW_DEF: return "WINDOW_DEF";
    case AST_COMMIT: return "COMMIT";
    case AST_ROLLBACK: return "ROLLBACK";
    case AST_SAVEPOINT: return "SAVEPOINT";
    case AST_RELEASE_SAVEPOINT: return "RELEASE_SAVEPOINT";
    case AST_START_TRANSACTION: return "START_TRANSACTION";
    case AST_SET_TRANSACTION: return "SET_TRANSACTION";
    case AST_CONNECT: return "CONNECT";
    case AST_DISCONNECT: return "DISCONNECT";
    case AST_SET_CONNECTION: return "SET_CONNECTION";
    case AST_SET_SCHEMA: return "SET_SCHEMA";
    case AST_SET_CATALOG: return "SET_CATALOG";
    case AST_SET_ROLE: return "SET_ROLE";
    case AST_SET_TIME_ZONE: return "SET_TIME_ZONE";
    case AST_SET_NAMES: return "SET_NAMES";
    case AST_SET_PATH: return "SET_PATH";
    case AST_SET_SESSION_AUTHORIZATION: return "SET_SESSION_AUTHORIZATION";
    case AST_SET_CONSTRAINTS: return "SET_CONSTRAINTS";
    case AST_FOR_STMT: return "FOR_STMT";
    case AST_CASE_STMT: return "CASE_STMT";
    case AST_DECLARE_VAR: return "DECLARE_VAR";
    case AST_SET_VAR: return "SET_VAR";
    case AST_SCRIPT: return "SCRIPT";
    case AST_STMT_LIST: return "STMT_LIST";
    case AST_EMPTY_STMT: return "EMPTY_STMT";
    case AST_METHOD_INVOCATION: return "METHOD_INVOCATION";
    case AST_STATIC_METHOD: return "STATIC_METHOD";
    case AST_NEW: return "NEW";
    case AST_DEREFERENCE_OP: return "DEREFERENCE_OP";
    case AST_CREATE_MODULE: return "CREATE_MODULE";
    case AST_DROP_MODULE: return "DROP_MODULE";
    case AST_CREATE_TRANSFORM: return "CREATE_TRANSFORM";
    case AST_DROP_TRANSFORM: return "DROP_TRANSFORM";
    case AST_TRANSFORM_GROUP: return "TRANSFORM_GROUP";
    case AST_TRANSFORM_ELEMENT: return "TRANSFORM_ELEMENT";
    case AST_FREE_LOCATOR: return "FREE_LOCATOR";
    case AST_HOLD_LOCATOR: return "HOLD_LOCATOR";
    }
    return "UNKNOWN";
}

const char *op_name(Operator op) {
    switch (op) {
    case OP_ADD: return "+";
    case OP_SUB: return "-";
    case OP_MUL: return "*";
    case OP_DIV: return "/";
    case OP_MOD: return "%";
    case OP_CONCAT: return "||";
    case OP_EQ: return "=";
    case OP_NE: return "<>";
    case OP_LT: return "<";
    case OP_LE: return "<=";
    case OP_GT: return ">";
    case OP_GE: return ">=";
    case OP_AND: return "AND";
    case OP_OR: return "OR";
    case OP_NOT: return "NOT";
    case OP_UNARY_PLUS: return "+";
    case OP_UNARY_MINUS: return "-";
    default: return "?";
    }
}

const char *join_type_name(JoinType jt) {
    switch (jt) {
    case JOIN_INNER: return "INNER";
    case JOIN_LEFT: return "LEFT";
    case JOIN_RIGHT: return "RIGHT";
    case JOIN_FULL: return "FULL";
    case JOIN_CROSS: return "CROSS";
    case JOIN_NATURAL: return "NATURAL";
    case JOIN_UNION: return "UNION";
    default: return "?";
    }
}

const char *setop_name(SetOpType st) {
    switch (st) {
    case SETOP_UNION: return "UNION";
    case SETOP_INTERSECT: return "INTERSECT";
    case SETOP_EXCEPT: return "EXCEPT";
    default: return "?";
    }
}

const char *datatype_name(DataTypeKind dt) {
    switch (dt) {
    case DT_CHAR: return "CHAR";
    case DT_VARCHAR: return "VARCHAR";
    case DT_CLOB: return "CLOB";
    case DT_NCHAR: return "NCHAR";
    case DT_NVARCHAR: return "NVARCHAR";
    case DT_NCLOB: return "NCLOB";
    case DT_SMALLINT: return "SMALLINT";
    case DT_INTEGER: return "INTEGER";
    case DT_BIGINT: return "BIGINT";
    case DT_NUMERIC: return "NUMERIC";
    case DT_DECIMAL: return "DECIMAL";
    case DT_FLOAT: return "FLOAT";
    case DT_REAL: return "REAL";
    case DT_DOUBLE: return "DOUBLE PRECISION";
    case DT_BOOLEAN: return "BOOLEAN";
    case DT_DATE: return "DATE";
    case DT_TIME: return "TIME";
    case DT_TIMESTAMP: return "TIMESTAMP";
    case DT_INTERVAL: return "INTERVAL";
    case DT_BIT: return "BIT";
    case DT_BIT_VARYING: return "BIT VARYING";
    case DT_BLOB: return "BLOB";
    case DT_ARRAY: return "ARRAY";
    case DT_ROW: return "ROW";
    case DT_REF: return "REF";
    default: return "?";
    }
}

const char *aggregate_name(AggregateType at) {
    switch (at) {
    case AGG_COUNT: return "COUNT";
    case AGG_COUNT_STAR: return "COUNT(*)";
    case AGG_SUM: return "SUM";
    case AGG_AVG: return "AVG";
    case AGG_MIN: return "MIN";
    case AGG_MAX: return "MAX";
    case AGG_EVERY: return "EVERY";
    case AGG_ANY: return "ANY";
    case AGG_SOME: return "SOME";
    default: return "?";
    }
}

const char *interval_field_name(IntervalField f) {
    switch (f) {
    case INTV_YEAR: return "YEAR";
    case INTV_MONTH: return "MONTH";
    case INTV_DAY: return "DAY";
    case INTV_HOUR: return "HOUR";
    case INTV_MINUTE: return "MINUTE";
    case INTV_SECOND: return "SECOND";
    case INTV_TIMEZONE_HOUR: return "TIMEZONE_HOUR";
    case INTV_TIMEZONE_MINUTE: return "TIMEZONE_MINUTE";
    }
    return "?";
}

static const char *isolation_level_name(IsolationLevel iso) {
    switch (iso) {
    case ISO_READ_UNCOMMITTED: return "READ UNCOMMITTED";
    case ISO_READ_COMMITTED: return "READ COMMITTED";
    case ISO_REPEATABLE_READ: return "REPEATABLE READ";
    case ISO_SERIALIZABLE: return "SERIALIZABLE";
    }
    return "?";
}

static const char *tx_access_mode_name(TxAccessMode mode) {
    switch (mode) {
    case TX_READ_WRITE: return "READ WRITE";
    case TX_READ_ONLY: return "READ ONLY";
    }
    return "?";
}

/* ========== AST Printer ========== */

static void print_indent(int indent) {
    for (int i = 0; i < indent; i++) printf("  ");
}

static void print_list(AstList *list, int indent);

void ast_print(AstNode *node, int indent) {
    if (!node) return;
    print_indent(indent);
    printf("%s", ast_kind_name(node->kind));

    switch (node->kind) {
    case AST_INT_LIT:
        printf(": %lld\n", node->data.int_val);
        break;
    case AST_DECIMAL_LIT:
        printf(": %g\n", node->data.decimal_val);
        break;
    case AST_STRING_LIT:
    case AST_DATE_LIT:
    case AST_TIME_LIT:
    case AST_TIMESTAMP_LIT:
    case AST_INTERVAL_LIT:
    case AST_BIT_LIT:
    case AST_HEX_LIT:
        printf(": '%s'\n", node->data.str_val ? node->data.str_val : "");
        break;
    case AST_BOOL_LIT:
        printf(": %s\n", node->data.bool_val ? "TRUE" : "FALSE");
        break;
    case AST_NULL_LIT:
    case AST_PARAM_MARKER:
        printf("\n");
        break;
    case AST_IDENT:
        printf(": %s\n", node->data.ident.name ? node->data.ident.name : "");
        break;
    case AST_QUALIFIED_NAME:
    case AST_COLUMN_REF:
    case AST_QUALIFIED_STAR:
        printf("\n");
        print_list(node->data.qualified_name.parts, indent + 1);
        break;
    case AST_STAR:
        printf("\n");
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
    case AST_BETWEEN:
    case AST_NOT_BETWEEN:
        printf("%s\n", node->data.between.symmetric ? " SYMMETRIC" : "");
        print_indent(indent + 1); printf("expr:\n");
        ast_print(node->data.between.expr, indent + 2);
        print_indent(indent + 1); printf("low:\n");
        ast_print(node->data.between.low, indent + 2);
        print_indent(indent + 1); printf("high:\n");
        ast_print(node->data.between.high, indent + 2);
        break;
    case AST_IN_LIST:
    case AST_NOT_IN_LIST:
        printf("\n");
        print_indent(indent + 1); printf("expr:\n");
        ast_print(node->data.in_list.expr, indent + 2);
        print_indent(indent + 1); printf("values:\n");
        print_list(node->data.in_list.values, indent + 2);
        break;
    case AST_IN_SUBQUERY:
    case AST_NOT_IN_SUBQUERY:
        printf("\n");
        print_indent(indent + 1); printf("expr:\n");
        ast_print(node->data.in_subquery.expr, indent + 2);
        print_indent(indent + 1); printf("subquery:\n");
        ast_print(node->data.in_subquery.subquery, indent + 2);
        break;
    case AST_LIKE:
    case AST_NOT_LIKE:
    case AST_SIMILAR_TO:
    case AST_NOT_SIMILAR_TO:
        printf("\n");
        ast_print(node->data.like.expr, indent + 1);
        ast_print(node->data.like.pattern, indent + 1);
        if (node->data.like.escape) ast_print(node->data.like.escape, indent + 1);
        break;
    case AST_IS_NULL:
    case AST_IS_NOT_NULL:
    case AST_IS_TRUE:
    case AST_IS_FALSE:
    case AST_IS_UNKNOWN:
    case AST_IS_NOT_TRUE:
    case AST_IS_NOT_FALSE:
    case AST_IS_NOT_UNKNOWN:
        printf("\n");
        ast_print(node->data.is_pred.expr, indent + 1);
        break;
    case AST_EXISTS:
    case AST_UNIQUE_PRED:
        printf("\n");
        ast_print(node->data.exists_pred.subquery, indent + 1);
        break;
    case AST_OVERLAPS:
        printf("\n");
        ast_print(node->data.overlaps.left, indent + 1);
        ast_print(node->data.overlaps.right, indent + 1);
        break;
    case AST_QUANTIFIED_COMP:
        printf(": %s\n", op_name(node->data.quant_comp.op));
        ast_print(node->data.quant_comp.left, indent + 1);
        ast_print(node->data.quant_comp.subquery, indent + 1);
        break;
    case AST_IS_DISTINCT_FROM:
    case AST_IS_NOT_DISTINCT_FROM:
        printf("\n");
        ast_print(node->data.overlaps.left, indent + 1);
        ast_print(node->data.overlaps.right, indent + 1);
        break;
    case AST_IS_OF:
    case AST_IS_NOT_OF:
        printf("\n");
        print_indent(indent + 1); printf("expr:\n");
        ast_print(node->data.is_of.expr, indent + 2);
        print_indent(indent + 1); printf("types:\n");
        print_list(node->data.is_of.type_list, indent + 2);
        break;
    case AST_TREAT:
        printf("\n");
        print_indent(indent + 1); printf("expr:\n");
        ast_print(node->data.treat.expr, indent + 2);
        print_indent(indent + 1); printf("AS:\n");
        ast_print(node->data.treat.target_type, indent + 2);
        break;
    case AST_SPECIFICTYPE:
        printf("\n");
        print_indent(indent + 1); printf("expr:\n");
        ast_print(node->data.specifictype.expr, indent + 2);
        break;
    case AST_CASE_SIMPLE:
        printf("\n");
        print_indent(indent + 1); printf("operand:\n");
        ast_print(node->data.case_simple.operand, indent + 2);
        print_indent(indent + 1); printf("when_clauses:\n");
        print_list(node->data.case_simple.when_clauses, indent + 2);
        if (node->data.case_simple.else_result) {
            print_indent(indent + 1); printf("else:\n");
            ast_print(node->data.case_simple.else_result, indent + 2);
        }
        break;
    case AST_CASE_SEARCHED:
        printf("\n");
        print_indent(indent + 1); printf("when_clauses:\n");
        print_list(node->data.case_searched.when_clauses, indent + 2);
        if (node->data.case_searched.else_result) {
            print_indent(indent + 1); printf("else:\n");
            ast_print(node->data.case_searched.else_result, indent + 2);
        }
        break;
    case AST_WHEN_CLAUSE:
        printf("\n");
        print_indent(indent + 1); printf("when:\n");
        ast_print(node->data.when_clause.when_expr, indent + 2);
        print_indent(indent + 1); printf("then:\n");
        ast_print(node->data.when_clause.then_result, indent + 2);
        break;
    case AST_FUNC_CALL:
        printf(": %s\n", node->data.func_call.name ? node->data.func_call.name : "");
        print_list(node->data.func_call.args, indent + 1);
        break;
    case AST_AGGREGATE:
        printf(": %s%s\n", node->data.aggregate.is_distinct ? "DISTINCT " : "", aggregate_name(node->data.aggregate.agg_type));
        if (node->data.aggregate.expr) ast_print(node->data.aggregate.expr, indent + 1);
        break;
    case AST_CAST:
        printf("\n");
        ast_print(node->data.cast.expr, indent + 1);
        ast_print(node->data.cast.data_type, indent + 1);
        break;
    case AST_COALESCE:
        printf("\n");
        print_list(node->data.coalesce.args, indent + 1);
        break;
    case AST_NULLIF:
        printf("\n");
        ast_print(node->data.nullif.expr1, indent + 1);
        ast_print(node->data.nullif.expr2, indent + 1);
        break;
    case AST_EXTRACT:
        printf(": %s\n", interval_field_name(node->data.extract.field));
        ast_print(node->data.extract.source, indent + 1);
        break;
    case AST_SUBSTRING:
        printf("\n");
        ast_print(node->data.substring.str, indent + 1);
        ast_print(node->data.substring.start, indent + 1);
        if (node->data.substring.length) ast_print(node->data.substring.length, indent + 1);
        break;
    case AST_TRIM:
        printf("\n");
        ast_print(node->data.trim.source, indent + 1);
        break;
    case AST_POSITION:
        printf("\n");
        ast_print(node->data.position.search, indent + 1);
        ast_print(node->data.position.source, indent + 1);
        break;
    case AST_UPPER:
    case AST_LOWER:
    case AST_CHAR_LENGTH:
    case AST_OCTET_LENGTH:
    case AST_BIT_LENGTH:
    case AST_CARDINALITY:
        printf("\n");
        ast_print(node->data.is_pred.expr, indent + 1);
        break;
    case AST_MOD_FUNC:
        printf("\n");
        ast_print(node->data.mod_func.dividend, indent + 1);
        ast_print(node->data.mod_func.divisor, indent + 1);
        break;
    case AST_OVERLAY:
        printf("\n");
        ast_print(node->data.overlay.str, indent + 1);
        ast_print(node->data.overlay.placement, indent + 1);
        ast_print(node->data.overlay.start, indent + 1);
        if (node->data.overlay.length) ast_print(node->data.overlay.length, indent + 1);
        break;
    case AST_CONVERT:
        printf(" (USING %s)\n", node->data.convert_func.conversion_name ? node->data.convert_func.conversion_name : "?");
        ast_print(node->data.convert_func.expr, indent + 1);
        break;
    case AST_TRANSLATE:
        printf(" (USING %s)\n", node->data.translate_func.translation_name ? node->data.translate_func.translation_name : "?");
        ast_print(node->data.translate_func.expr, indent + 1);
        break;
    case AST_COLLATE:
        printf(" (COLLATE %s)\n", node->data.collate_expr.collation_name ? node->data.collate_expr.collation_name : "?");
        ast_print(node->data.collate_expr.expr, indent + 1);
        break;
    case AST_AT_TIME_ZONE:
        printf("\n");
        ast_print(node->data.at_time_zone.expr, indent + 1);
        print_indent(indent + 1); printf("zone:\n");
        ast_print(node->data.at_time_zone.time_zone, indent + 2);
        break;
    case AST_AT_LOCAL:
        printf("\n");
        ast_print(node->data.at_local.expr, indent + 1);
        break;
    case AST_SUBQUERY:
    case AST_SCALAR_SUBQUERY:
        printf("\n");
        ast_print(node->data.subquery.query, indent + 1);
        break;
    case AST_QUERY:
        printf("\n");
        if (node->data.query.with_clause) ast_print(node->data.query.with_clause, indent + 1);
        ast_print(node->data.query.body, indent + 1);
        if (node->data.query.order_by) ast_print(node->data.query.order_by, indent + 1);
        break;
    case AST_SELECT:
        printf("%s%s\n", node->data.select_stmt.is_distinct ? " DISTINCT" : "", node->data.select_stmt.is_all ? " ALL" : "");
        print_indent(indent + 1); printf("items:\n");
        print_list(node->data.select_stmt.items, indent + 2);
        if (node->data.select_stmt.into_targets) {
            print_indent(indent + 1); printf("INTO:\n");
            print_list(node->data.select_stmt.into_targets, indent + 2);
        }
        if (node->data.select_stmt.from) ast_print(node->data.select_stmt.from, indent + 1);
        if (node->data.select_stmt.where) ast_print(node->data.select_stmt.where, indent + 1);
        if (node->data.select_stmt.group_by) ast_print(node->data.select_stmt.group_by, indent + 1);
        if (node->data.select_stmt.having) ast_print(node->data.select_stmt.having, indent + 1);
        if (node->data.select_stmt.window_defs) {
            print_indent(indent + 1); printf("WINDOW:\n");
            print_list(node->data.select_stmt.window_defs, indent + 2);
        }
        break;
    case AST_SELECT_ITEM:
        if (node->data.select_item.alias) {
            printf(" AS %s\n", node->data.select_item.alias);
        } else {
            printf("\n");
        }
        ast_print(node->data.select_item.expr, indent + 1);
        break;
    case AST_FROM:
        printf("\n");
        print_list(node->data.from_clause.tables, indent + 1);
        break;
    case AST_TABLE_REF:
        if (node->data.table_ref.is_only) {
            printf(" ONLY");
        }
        if (node->data.table_ref.alias) {
            printf(" AS %s\n", node->data.table_ref.alias);
        } else {
            printf("\n");
        }
        ast_print(node->data.table_ref.table, indent + 1);
        break;
    case AST_DERIVED_TABLE:
        printf(" AS %s\n", node->data.derived_table.alias ? node->data.derived_table.alias : "");
        ast_print(node->data.derived_table.subquery, indent + 1);
        break;
    case AST_LATERAL:
        printf("\n");
        ast_print(node->data.lateral.subquery, indent + 1);
        break;
    case AST_JOIN:
        printf(": %s\n", join_type_name(node->data.join.join_type));
        print_indent(indent + 1); printf("left:\n");
        ast_print(node->data.join.left, indent + 2);
        print_indent(indent + 1); printf("right:\n");
        ast_print(node->data.join.right, indent + 2);
        if (node->data.join.condition) {
            print_indent(indent + 1); printf("condition:\n");
            ast_print(node->data.join.condition, indent + 2);
        }
        break;
    case AST_JOIN_USING:
        printf("\n");
        print_list(node->data.join_using.columns, indent + 1);
        break;
    case AST_JOIN_ON:
    case AST_WHERE:
    case AST_HAVING:
        printf("\n");
        ast_print(node->data.where_clause.condition, indent + 1);
        break;
    case AST_GROUP_BY:
        printf("\n");
        print_list(node->data.group_by.items, indent + 1);
        break;
    case AST_GROUPING_ELEM:
        printf("\n");
        print_list(node->data.grouping_elem.columns, indent + 1);
        break;
    case AST_ORDER_BY:
        printf("\n");
        print_list(node->data.order_by.specs, indent + 1);
        break;
    case AST_SORT_SPEC:
        printf("%s%s%s\n", node->data.sort_spec.is_desc ? " DESC" : " ASC",
               node->data.sort_spec.nulls_first ? " NULLS FIRST" : "",
               node->data.sort_spec.nulls_last ? " NULLS LAST" : "");
        ast_print(node->data.sort_spec.expr, indent + 1);
        break;
    case AST_WITH:
        printf("%s\n", node->data.with_clause.is_recursive ? " RECURSIVE" : "");
        print_list(node->data.with_clause.ctes, indent + 1);
        break;
    case AST_CTE:
        printf(": %s\n", node->data.cte.name ? node->data.cte.name : "");
        if (node->data.cte.column_names) print_list(node->data.cte.column_names, indent + 1);
        ast_print(node->data.cte.query, indent + 1);
        if (node->data.cte.search_clause) ast_print(node->data.cte.search_clause, indent + 1);
        if (node->data.cte.cycle_clause) ast_print(node->data.cte.cycle_clause, indent + 1);
        break;
    case AST_SEARCH_CLAUSE:
        printf(": %s SET %s\n",
               node->data.search_clause.order ? node->data.search_clause.order : "",
               node->data.search_clause.seq_col ? node->data.search_clause.seq_col : "");
        if (node->data.search_clause.sort_list)
            print_list(node->data.search_clause.sort_list, indent + 1);
        break;
    case AST_CYCLE_CLAUSE:
        printf(": SET %s USING %s\n",
               node->data.cycle_clause.mark_col ? node->data.cycle_clause.mark_col : "",
               node->data.cycle_clause.path_col ? node->data.cycle_clause.path_col : "");
        if (node->data.cycle_clause.columns)
            print_list(node->data.cycle_clause.columns, indent + 1);
        if (node->data.cycle_clause.mark_val)
            ast_print(node->data.cycle_clause.mark_val, indent + 1);
        if (node->data.cycle_clause.default_val)
            ast_print(node->data.cycle_clause.default_val, indent + 1);
        break;
    case AST_SET_OP:
        printf(": %s%s%s\n", setop_name(node->data.set_op.op_type),
               node->data.set_op.is_all ? " ALL" : "",
               node->data.set_op.is_corresponding ? " CORRESPONDING" : "");
        if (node->data.set_op.corresponding_columns) {
            print_indent(indent + 1); printf("corresponding_by:\n");
            print_list(node->data.set_op.corresponding_columns, indent + 2);
        }
        ast_print(node->data.set_op.left, indent + 1);
        ast_print(node->data.set_op.right, indent + 1);
        break;
    case AST_VALUES:
        printf("\n");
        print_list(node->data.values.rows, indent + 1);
        break;
    case AST_ROW:
        printf("\n");
        print_list(node->data.row.exprs, indent + 1);
        break;
    case AST_INSERT:
        printf("\n");
        print_indent(indent + 1); printf("table:\n");
        ast_print(node->data.insert_stmt.table, indent + 2);
        if (node->data.insert_stmt.columns) {
            print_indent(indent + 1); printf("columns:\n");
            print_list(node->data.insert_stmt.columns, indent + 2);
        }
        print_indent(indent + 1); printf("source:\n");
        ast_print(node->data.insert_stmt.source, indent + 2);
        break;
    case AST_UPDATE:
        printf("%s%s%s\n",
               node->data.update_stmt.is_only ? " ONLY" : "",
               node->data.update_stmt.alias ? " AS " : "",
               node->data.update_stmt.alias ? node->data.update_stmt.alias : "");
        print_indent(indent + 1); printf("table:\n");
        ast_print(node->data.update_stmt.table, indent + 2);
        print_indent(indent + 1); printf("set:\n");
        print_list(node->data.update_stmt.set_clauses, indent + 2);
        if (node->data.update_stmt.cursor_name) {
            print_indent(indent + 1); printf("WHERE CURRENT OF: %s\n", node->data.update_stmt.cursor_name);
        } else if (node->data.update_stmt.where) {
            ast_print(node->data.update_stmt.where, indent + 1);
        }
        break;
    case AST_SET_CLAUSE:
        printf("\n");
        ast_print(node->data.set_clause.column, indent + 1);
        ast_print(node->data.set_clause.value, indent + 1);
        break;
    case AST_DELETE:
        printf("%s%s%s\n",
               node->data.delete_stmt.is_only ? " ONLY" : "",
               node->data.delete_stmt.alias ? " AS " : "",
               node->data.delete_stmt.alias ? node->data.delete_stmt.alias : "");
        print_indent(indent + 1); printf("table:\n");
        ast_print(node->data.delete_stmt.table, indent + 2);
        if (node->data.delete_stmt.cursor_name) {
            print_indent(indent + 1); printf("WHERE CURRENT OF: %s\n", node->data.delete_stmt.cursor_name);
        } else if (node->data.delete_stmt.where) {
            ast_print(node->data.delete_stmt.where, indent + 1);
        }
        break;
    case AST_DEFAULT_VALUES:
        printf("\n");
        break;
    case AST_CREATE_TABLE:
        printf("%s%s\n", node->data.create_table.is_temp ? " TEMPORARY" : "",
               node->data.create_table.is_global ? " GLOBAL" : "");
        ast_print(node->data.create_table.name, indent + 1);
        print_list(node->data.create_table.elements, indent + 1);
        break;
    case AST_COLUMN_DEF:
        printf(": %s\n", node->data.column_def.name ? node->data.column_def.name : "");
        ast_print(node->data.column_def.data_type, indent + 1);
        if (node->data.column_def.constraints) print_list(node->data.column_def.constraints, indent + 1);
        break;
    case AST_DATA_TYPE:
        printf(": %s", datatype_name(node->data.data_type.type_kind));
        if (node->data.data_type.precision > 0) {
            printf("(%d", node->data.data_type.precision);
            if (node->data.data_type.scale > 0) printf(",%d", node->data.data_type.scale);
            printf(")");
        }
        if (node->data.data_type.with_tz) printf(" WITH TIME ZONE");
        if (node->data.data_type.type_kind == DT_ARRAY &&
            node->data.data_type.array_size > 0) {
            printf("[%d]", node->data.data_type.array_size);
        }
        printf("\n");
        if (node->data.data_type.interval_qual) ast_print(node->data.data_type.interval_qual, indent + 1);
        if (node->data.data_type.element_type) ast_print(node->data.data_type.element_type, indent + 1);
        break;
    case AST_INTERVAL_QUAL:
        printf(": %s TO %s\n", interval_field_name(node->data.interval_qual.start_field),
               interval_field_name(node->data.interval_qual.end_field));
        break;
    case AST_NOT_NULL_CONSTRAINT:
        printf("\n");
        break;
    case AST_DEFAULT_CLAUSE:
        printf("\n");
        ast_print(node->data.default_clause.value, indent + 1);
        break;
    case AST_PRIMARY_KEY:
    case AST_UNIQUE_CONSTRAINT:
        if (node->data.pk_constraint.constraint_name) {
            printf(": %s\n", node->data.pk_constraint.constraint_name);
        } else {
            printf("\n");
        }
        if (node->data.pk_constraint.columns) print_list(node->data.pk_constraint.columns, indent + 1);
        break;
    case AST_FOREIGN_KEY:
        printf("\n");
        if (node->data.fk_constraint.columns) {
            print_indent(indent + 1); printf("columns:\n");
            print_list(node->data.fk_constraint.columns, indent + 2);
        }
        print_indent(indent + 1); printf("references:\n");
        ast_print(node->data.fk_constraint.ref_table, indent + 2);
        if (node->data.fk_constraint.ref_columns) print_list(node->data.fk_constraint.ref_columns, indent + 2);
        break;
    case AST_REFERENCES:
        printf("\n");
        ast_print(node->data.fk_constraint.ref_table, indent + 1);
        if (node->data.fk_constraint.ref_columns) print_list(node->data.fk_constraint.ref_columns, indent + 1);
        break;
    case AST_CHECK_CONSTRAINT:
        printf("\n");
        ast_print(node->data.check_constraint.condition, indent + 1);
        break;
    case AST_TABLE_CONSTRAINT:
        if (node->data.table_constraint.constraint_name) {
            printf(": %s\n", node->data.table_constraint.constraint_name);
        } else {
            printf("\n");
        }
        ast_print(node->data.table_constraint.constraint, indent + 1);
        break;
    case AST_CONSTRAINT_NAME:
        printf(": %s\n", node->data.ident.name ? node->data.ident.name : "");
        break;
    case AST_CREATE_VIEW:
        printf("%s\n", node->data.create_view.is_recursive ? " RECURSIVE" : "");
        ast_print(node->data.create_view.name, indent + 1);
        if (node->data.create_view.columns) print_list(node->data.create_view.columns, indent + 1);
        ast_print(node->data.create_view.query, indent + 1);
        break;
    case AST_DROP_TABLE:
    case AST_DROP_VIEW:
    case AST_DROP_INDEX:
        printf("%s%s\n", node->data.drop_stmt.if_exists ? " IF EXISTS" : "",
               node->data.drop_stmt.cascade ? " CASCADE" : "");
        ast_print(node->data.drop_stmt.name, indent + 1);
        break;
    case AST_CREATE_INDEX:
        printf(": %s%s\n", node->data.create_index.is_unique ? "UNIQUE " : "",
               node->data.create_index.name ? node->data.create_index.name : "");
        ast_print(node->data.create_index.table, indent + 1);
        print_list(node->data.create_index.columns, indent + 1);
        break;
    case AST_ALTER_TABLE:
        printf("\n");
        ast_print(node->data.alter_table.table, indent + 1);
        print_list(node->data.alter_table.actions, indent + 1);
        break;
    case AST_ALTER_ACTION:
        printf(": %s\n", node->data.alter_action.action_type);
        if (node->data.alter_action.target)
            ast_print(node->data.alter_action.target, indent + 1);
        if (node->data.alter_action.value)
            ast_print(node->data.alter_action.value, indent + 1);
        break;
    case AST_CREATE_SCHEMA:
        printf(": %s", node->data.create_schema.name ? node->data.create_schema.name : "");
        if (node->data.create_schema.authorization)
            printf(" AUTHORIZATION %s", node->data.create_schema.authorization);
        printf("\n");
        break;
    case AST_DROP_SCHEMA:
        printf(": %s%s\n", node->data.drop_schema.name,
               node->data.drop_schema.cascade ? " CASCADE" : "");
        break;
    case AST_CREATE_DOMAIN:
        printf(": %s\n", node->data.create_domain.name);
        ast_print(node->data.create_domain.data_type, indent + 1);
        if (node->data.create_domain.default_val) {
            print_indent(indent + 1); printf("DEFAULT:\n");
            ast_print(node->data.create_domain.default_val, indent + 2);
        }
        if (node->data.create_domain.check) {
            print_indent(indent + 1); printf("CHECK:\n");
            ast_print(node->data.create_domain.check, indent + 2);
        }
        break;
    case AST_ALTER_DOMAIN:
        printf(": %s %s\n", node->data.alter_domain.name, node->data.alter_domain.action_type);
        if (node->data.alter_domain.value)
            ast_print(node->data.alter_domain.value, indent + 1);
        break;
    case AST_DROP_DOMAIN:
        printf(": %s%s\n", node->data.drop_domain.name,
               node->data.drop_domain.cascade ? " CASCADE" : "");
        break;
    case AST_CREATE_CHARSET:
        printf(": %s AS GET %s%s%s\n", node->data.create_charset.name,
               node->data.create_charset.source_charset,
               node->data.create_charset.collation ? " COLLATE " : "",
               node->data.create_charset.collation ? node->data.create_charset.collation : "");
        break;
    case AST_DROP_CHARSET:
        printf(": %s%s\n", node->data.drop_charset.name,
               node->data.drop_charset.cascade ? " CASCADE" : "");
        break;
    case AST_CREATE_COLLATION:
        printf(": %s FOR %s FROM %s%s\n", node->data.create_collation.name,
               node->data.create_collation.for_charset,
               node->data.create_collation.from_collation,
               node->data.create_collation.pad_space ? " PAD SPACE" : " NO PAD");
        break;
    case AST_DROP_COLLATION:
        printf(": %s%s\n", node->data.drop_collation.name,
               node->data.drop_collation.cascade ? " CASCADE" : "");
        break;
    case AST_CREATE_TRANSLATION:
        printf(": %s FOR %s TO %s FROM %s\n", node->data.create_translation.name,
               node->data.create_translation.source_charset,
               node->data.create_translation.target_charset,
               node->data.create_translation.from_translation);
        break;
    case AST_DROP_TRANSLATION:
        printf(": %s%s\n", node->data.drop_translation.name,
               node->data.drop_translation.cascade ? " CASCADE" : "");
        break;
    case AST_CREATE_TYPE:
        printf("%s%s\n",
               node->data.create_type.is_instantiable ? "" : " NOT INSTANTIABLE",
               node->data.create_type.is_final ? " FINAL" : " NOT FINAL");
        print_indent(indent + 1); printf("name:\n");
        ast_print(node->data.create_type.name, indent + 2);
        if (node->data.create_type.under_type) {
            print_indent(indent + 1); printf("UNDER:\n");
            ast_print(node->data.create_type.under_type, indent + 2);
        }
        if (node->data.create_type.attributes && node->data.create_type.attributes->count > 0) {
            print_indent(indent + 1); printf("attributes:\n");
            print_list(node->data.create_type.attributes, indent + 2);
        }
        break;
    case AST_ATTRIBUTE_DEF:
        printf(": %s\n", node->data.attribute_def.name);
        print_indent(indent + 1); printf("type:\n");
        ast_print(node->data.attribute_def.data_type, indent + 2);
        break;
    case AST_ALTER_TYPE:
        printf(": %s%s\n", node->data.alter_type.action,
               node->data.alter_type.cascade ? " CASCADE" : "");
        print_indent(indent + 1); printf("type:\n");
        ast_print(node->data.alter_type.type_name, indent + 2);
        if (node->data.alter_type.attr_def) {
            print_indent(indent + 1); printf("attribute:\n");
            ast_print(node->data.alter_type.attr_def, indent + 2);
        }
        if (node->data.alter_type.attr_name) {
            print_indent(indent + 1); printf("attr_name: %s\n", node->data.alter_type.attr_name);
        }
        break;
    case AST_DROP_TYPE:
        printf("%s\n", node->data.drop_type.cascade ? " CASCADE" : "");
        print_indent(indent + 1); printf("type:\n");
        ast_print(node->data.drop_type.name, indent + 2);
        break;
    case AST_CREATE_CAST:
        printf("%s\n", node->data.create_cast.as_assignment ? " AS ASSIGNMENT" : "");
        print_indent(indent + 1); printf("source:\n");
        ast_print(node->data.create_cast.source_type, indent + 2);
        print_indent(indent + 1); printf("target:\n");
        ast_print(node->data.create_cast.target_type, indent + 2);
        if (node->data.create_cast.function_name) {
            print_indent(indent + 1); printf("WITH FUNCTION:\n");
            ast_print(node->data.create_cast.function_name, indent + 2);
        } else {
            print_indent(indent + 1); printf("WITHOUT FUNCTION\n");
        }
        break;
    case AST_DROP_CAST:
        printf("%s\n", node->data.drop_cast.cascade ? " CASCADE" : "");
        print_indent(indent + 1); printf("source:\n");
        ast_print(node->data.drop_cast.source_type, indent + 2);
        print_indent(indent + 1); printf("target:\n");
        ast_print(node->data.drop_cast.target_type, indent + 2);
        break;
    case AST_CREATE_ASSERTION:
        printf("\n");
        print_indent(indent + 1); printf("name:\n");
        ast_print(node->data.create_assertion.name, indent + 2);
        print_indent(indent + 1); printf("check:\n");
        ast_print(node->data.create_assertion.check_expr, indent + 2);
        break;
    case AST_DROP_ASSERTION:
        printf("%s\n", node->data.drop_assertion.cascade ? " CASCADE" : "");
        print_indent(indent + 1); printf("name:\n");
        ast_print(node->data.drop_assertion.name, indent + 2);
        break;
    case AST_MATCH_PRED:
        printf("%s%s\n",
               node->data.match_pred.is_unique ? " UNIQUE" : "",
               node->data.match_pred.match_type == MATCH_SIMPLE ? " SIMPLE" :
               node->data.match_pred.match_type == MATCH_PARTIAL ? " PARTIAL" :
               node->data.match_pred.match_type == MATCH_FULL ? " FULL" : "");
        print_indent(indent + 1); printf("row:\n");
        ast_print(node->data.match_pred.row_expr, indent + 2);
        print_indent(indent + 1); printf("subquery:\n");
        ast_print(node->data.match_pred.subquery, indent + 2);
        break;
    case AST_GET_DIAGNOSTICS:
        printf("%s\n", node->data.get_diagnostics.is_exception ? " EXCEPTION" : "");
        if (node->data.get_diagnostics.exception_number) {
            print_indent(indent + 1); printf("exception_number:\n");
            ast_print(node->data.get_diagnostics.exception_number, indent + 2);
        }
        print_indent(indent + 1); printf("items:\n");
        if (node->data.get_diagnostics.items) {
            print_list(node->data.get_diagnostics.items, indent + 2);
        }
        break;
    case AST_DIAGNOSTICS_ITEM:
        printf(": %s = %s\n", node->data.diagnostics_item.target_var,
               node->data.diagnostics_item.item_name);
        break;
    case AST_DECLARE_CURSOR:
        printf(": %s%s%s%s\n",
               node->data.declare_cursor.name,
               node->data.declare_cursor.is_scroll ? " SCROLL" : "",
               node->data.declare_cursor.is_insensitive ? " INSENSITIVE" : "",
               node->data.declare_cursor.with_hold ? " WITH HOLD" : "");
        ast_print(node->data.declare_cursor.query, indent + 1);
        break;
    case AST_ALLOCATE_CURSOR:
        printf(": %s FOR %s%s%s\n",
               node->data.allocate_cursor.name ? node->data.allocate_cursor.name : "",
               node->data.allocate_cursor.stmt_name ? node->data.allocate_cursor.stmt_name : "",
               node->data.allocate_cursor.is_scroll ? " SCROLL" : "",
               node->data.allocate_cursor.is_insensitive ? " INSENSITIVE" : "");
        break;
    case AST_OPEN_CURSOR:
        printf(": %s\n", node->data.open_cursor.name);
        break;
    case AST_FETCH:
        printf(": %s FROM %s\n",
               node->data.fetch.orientation ? node->data.fetch.orientation : "NEXT",
               node->data.fetch.cursor_name);
        if (node->data.fetch.offset)
            ast_print(node->data.fetch.offset, indent + 1);
        if (node->data.fetch.targets)
            print_list(node->data.fetch.targets, indent + 1);
        break;
    case AST_CLOSE_CURSOR:
        printf(": %s\n", node->data.close_cursor.name);
        break;
    case AST_GRANT:
        printf("%s\n", node->data.grant.with_grant_option ? " WITH GRANT OPTION" : "");
        if (node->data.grant.privileges)
            print_list(node->data.grant.privileges, indent + 1);
        if (node->data.grant.object_type)
            ast_print(node->data.grant.object_type, indent + 1);
        if (node->data.grant.object_name)
            ast_print(node->data.grant.object_name, indent + 1);
        if (node->data.grant.grantees)
            print_list(node->data.grant.grantees, indent + 1);
        break;
    case AST_REVOKE:
        printf("%s%s\n",
               node->data.revoke.grant_option_for ? " GRANT OPTION FOR" : "",
               node->data.revoke.cascade ? " CASCADE" : "");
        if (node->data.revoke.privileges)
            print_list(node->data.revoke.privileges, indent + 1);
        if (node->data.revoke.object_type)
            ast_print(node->data.revoke.object_type, indent + 1);
        if (node->data.revoke.object_name)
            ast_print(node->data.revoke.object_name, indent + 1);
        if (node->data.revoke.grantees)
            print_list(node->data.revoke.grantees, indent + 1);
        break;
    case AST_PRIVILEGE:
        printf(": %s\n", node->data.privilege.priv_type ? node->data.privilege.priv_type : "ALL");
        if (node->data.privilege.columns)
            print_list(node->data.privilege.columns, indent + 1);
        break;
    case AST_CREATE_ROLE:
        printf(": %s%s\n", node->data.create_role.name,
               node->data.create_role.with_admin ? " WITH ADMIN" : "");
        break;
    case AST_DROP_ROLE:
        printf(": %s\n", node->data.drop_role.name);
        break;
    case AST_CREATE_TRIGGER:
        printf(": %s %s %s\n", node->data.create_trigger.name,
               node->data.create_trigger.timing, node->data.create_trigger.event);
        if (node->data.create_trigger.table) {
            print_indent(indent + 1); printf("ON:\n");
            ast_print(node->data.create_trigger.table, indent + 2);
        }
        if (node->data.create_trigger.for_each_row) {
            print_indent(indent + 1); printf("FOR EACH ROW\n");
        }
        if (node->data.create_trigger.when_condition) {
            print_indent(indent + 1); printf("WHEN:\n");
            ast_print(node->data.create_trigger.when_condition, indent + 2);
        }
        if (node->data.create_trigger.action) {
            print_indent(indent + 1); printf("ACTION:\n");
            ast_print(node->data.create_trigger.action, indent + 2);
        }
        break;
    case AST_DROP_TRIGGER:
        printf(": %s\n", node->data.drop_trigger.name);
        break;
    case AST_CREATE_PROCEDURE:
        printf(": %s\n", node->data.create_procedure.name);
        if (node->data.create_procedure.params) {
            print_indent(indent + 1); printf("PARAMS:\n");
            print_list(node->data.create_procedure.params, indent + 2);
        }
        if (node->data.create_procedure.body) {
            print_indent(indent + 1); printf("BODY:\n");
            ast_print(node->data.create_procedure.body, indent + 2);
        }
        break;
    case AST_CREATE_FUNCTION:
        printf(": %s\n", node->data.create_function.name);
        if (node->data.create_function.params) {
            print_indent(indent + 1); printf("PARAMS:\n");
            print_list(node->data.create_function.params, indent + 2);
        }
        if (node->data.create_function.return_type) {
            print_indent(indent + 1); printf("RETURNS:\n");
            ast_print(node->data.create_function.return_type, indent + 2);
        }
        if (node->data.create_function.body) {
            print_indent(indent + 1); printf("BODY:\n");
            ast_print(node->data.create_function.body, indent + 2);
        }
        break;
    case AST_DROP_PROCEDURE:
        printf(": %s%s\n", node->data.drop_procedure.name,
               node->data.drop_procedure.cascade ? " CASCADE" : "");
        break;
    case AST_DROP_FUNCTION:
        printf(": %s%s\n", node->data.drop_function.name,
               node->data.drop_function.cascade ? " CASCADE" : "");
        break;
    case AST_ALTER_ROUTINE:
        printf(": %s%s\n", node->data.alter_routine.name,
               node->data.alter_routine.has_restrict ? " RESTRICT" : "");
        if (node->data.alter_routine.characteristics && node->data.alter_routine.characteristics->count > 0) {
            print_indent(indent + 1); printf("characteristics:\n");
            print_list(node->data.alter_routine.characteristics, indent + 2);
        }
        break;
    case AST_CREATE_ORDERING:
        printf(": FOR %s ORDER %s BY %s WITH %s\n",
               node->data.create_ordering.type_name,
               node->data.create_ordering.ordering_type,
               node->data.create_ordering.order_by,
               node->data.create_ordering.routine_name);
        break;
    case AST_DROP_ORDERING:
        printf(": FOR %s%s\n", node->data.drop_ordering.type_name,
               node->data.drop_ordering.cascade ? " CASCADE" : "");
        break;
    case AST_ROW_TYPE_DEF:
        printf(":\n");
        if (node->data.row_type.fields) {
            print_list(node->data.row_type.fields, indent + 1);
        }
        break;
    case AST_REF_TYPE:
        printf(": REF(%s)%s\n", node->data.ref_type.ref_type,
               node->data.ref_type.scope_table ? node->data.ref_type.scope_table : "");
        break;
    case AST_DEREF:
        printf(":\n");
        if (node->data.deref_func.expr) {
            ast_print(node->data.deref_func.expr, indent + 1);
        }
        break;
    case AST_ARRAY_SUBSCRIPT:
        printf(":\n");
        print_indent(indent + 1); printf("array:\n");
        if (node->data.array_subscript.array) {
            ast_print(node->data.array_subscript.array, indent + 2);
        }
        print_indent(indent + 1); printf("index:\n");
        if (node->data.array_subscript.index) {
            ast_print(node->data.array_subscript.index, indent + 2);
        }
        break;
    case AST_ARRAY_CONSTRUCTOR:
        printf(":\n");
        if (node->data.array_constructor.elements) {
            print_list(node->data.array_constructor.elements, indent + 1);
        }
        break;
    case AST_UNNEST:
        printf("%s:\n", node->data.unnest.with_ordinality ? " WITH ORDINALITY" : "");
        if (node->data.unnest.collection) {
            ast_print(node->data.unnest.collection, indent + 1);
        }
        break;
    case AST_PREPARE:
        printf(": %s\n", node->data.prepare_stmt.stmt_name ? node->data.prepare_stmt.stmt_name : "(anon)");
        if (node->data.prepare_stmt.sql_expr) {
            print_indent(indent + 1); printf("SQL:\n");
            ast_print(node->data.prepare_stmt.sql_expr, indent + 2);
        }
        break;
    case AST_EXECUTE:
        printf(": %s\n", node->data.execute_stmt.stmt_name ? node->data.execute_stmt.stmt_name : "(anon)");
        if (node->data.execute_stmt.into_targets) {
            print_indent(indent + 1); printf("INTO:\n");
            print_list(node->data.execute_stmt.into_targets, indent + 2);
        }
        if (node->data.execute_stmt.using_sources) {
            print_indent(indent + 1); printf("USING:\n");
            print_list(node->data.execute_stmt.using_sources, indent + 2);
        }
        break;
    case AST_EXECUTE_IMMEDIATE:
        printf("\n");
        if (node->data.execute_immediate.sql_expr) {
            print_indent(indent + 1); printf("SQL:\n");
            ast_print(node->data.execute_immediate.sql_expr, indent + 2);
        }
        if (node->data.execute_immediate.into_targets) {
            print_indent(indent + 1); printf("INTO:\n");
            print_list(node->data.execute_immediate.into_targets, indent + 2);
        }
        if (node->data.execute_immediate.using_sources) {
            print_indent(indent + 1); printf("USING:\n");
            print_list(node->data.execute_immediate.using_sources, indent + 2);
        }
        break;
    case AST_DEALLOCATE_PREPARE:
        printf(": %s\n", node->data.deallocate_prepare.stmt_name ? node->data.deallocate_prepare.stmt_name : "(anon)");
        break;
    case AST_DESCRIBE:
        printf(": %s%s\n", node->data.describe_stmt.is_input ? "INPUT " : "OUTPUT ",
               node->data.describe_stmt.stmt_name ? node->data.describe_stmt.stmt_name : "(anon)");
        if (node->data.describe_stmt.descriptor_name) {
            print_indent(indent + 1); printf("DESCRIPTOR: %s\n", node->data.describe_stmt.descriptor_name);
        }
        break;
    case AST_ALLOCATE_DESCRIPTOR:
        printf(": %s\n", node->data.allocate_descriptor.descriptor_name ? node->data.allocate_descriptor.descriptor_name : "(anon)");
        if (node->data.allocate_descriptor.max_count) {
            print_indent(indent + 1); printf("MAX:\n");
            ast_print(node->data.allocate_descriptor.max_count, indent + 2);
        }
        break;
    case AST_DEALLOCATE_DESCRIPTOR:
        printf(": %s\n", node->data.deallocate_descriptor.descriptor_name ? node->data.deallocate_descriptor.descriptor_name : "(anon)");
        break;
    case AST_SET_DESCRIPTOR:
        printf(": %s\n", node->data.set_descriptor.descriptor_name ? node->data.set_descriptor.descriptor_name : "(anon)");
        if (node->data.set_descriptor.item_number) {
            print_indent(indent + 1); printf("ITEM:\n");
            ast_print(node->data.set_descriptor.item_number, indent + 2);
        }
        if (node->data.set_descriptor.assignments) {
            print_indent(indent + 1); printf("ASSIGNMENTS:\n");
            print_list(node->data.set_descriptor.assignments, indent + 2);
        }
        break;
    case AST_GET_DESCRIPTOR:
        printf(": %s\n", node->data.get_descriptor.descriptor_name ? node->data.get_descriptor.descriptor_name : "(anon)");
        if (node->data.get_descriptor.item_number) {
            print_indent(indent + 1); printf("ITEM:\n");
            ast_print(node->data.get_descriptor.item_number, indent + 2);
        }
        if (node->data.get_descriptor.assignments) {
            print_indent(indent + 1); printf("ASSIGNMENTS:\n");
            print_list(node->data.get_descriptor.assignments, indent + 2);
        }
        break;
    case AST_METHOD_INVOCATION:
        printf(": %s\n", node->data.method_invocation.method_name ? node->data.method_invocation.method_name : "(anon)");
        if (node->data.method_invocation.object) {
            print_indent(indent + 1); printf("OBJECT:\n");
            ast_print(node->data.method_invocation.object, indent + 2);
        }
        if (node->data.method_invocation.args) {
            print_indent(indent + 1); printf("ARGS:\n");
            print_list(node->data.method_invocation.args, indent + 2);
        }
        break;
    case AST_STATIC_METHOD:
        printf(": %s::%s\n",
               node->data.static_method.type_name ? node->data.static_method.type_name : "(type)",
               node->data.static_method.method_name ? node->data.static_method.method_name : "(method)");
        if (node->data.static_method.args) {
            print_indent(indent + 1); printf("ARGS:\n");
            print_list(node->data.static_method.args, indent + 2);
        }
        break;
    case AST_NEW:
        printf(": %s\n", node->data.new_expr.constructor_name ? node->data.new_expr.constructor_name : "(anon)");
        if (node->data.new_expr.args) {
            print_indent(indent + 1); printf("ARGS:\n");
            print_list(node->data.new_expr.args, indent + 2);
        }
        break;
    case AST_DEREFERENCE_OP:
        printf(": %s\n", node->data.dereference_op.attr_name ? node->data.dereference_op.attr_name : "(attr)");
        if (node->data.dereference_op.expr) {
            print_indent(indent + 1); printf("EXPR:\n");
            ast_print(node->data.dereference_op.expr, indent + 2);
        }
        break;
    case AST_CREATE_MODULE:
        printf(": %s\n", node->data.create_module.module_name ? node->data.create_module.module_name : "(anon)");
        if (node->data.create_module.charset) {
            print_indent(indent + 1); printf("CHARSET: %s\n", node->data.create_module.charset);
        }
        if (node->data.create_module.schema_name) {
            print_indent(indent + 1); printf("SCHEMA: %s\n", node->data.create_module.schema_name);
        }
        if (node->data.create_module.contents) {
            print_indent(indent + 1); printf("CONTENTS:\n");
            print_list(node->data.create_module.contents, indent + 2);
        }
        break;
    case AST_DROP_MODULE:
        printf(": %s%s\n",
               node->data.drop_module.module_name ? node->data.drop_module.module_name : "(anon)",
               node->data.drop_module.cascade ? " CASCADE" : " RESTRICT");
        break;
    case AST_CREATE_TRANSFORM:
        printf(":\n");
        if (node->data.create_transform.type_name) {
            print_indent(indent + 1); printf("FOR TYPE:\n");
            ast_print(node->data.create_transform.type_name, indent + 2);
        }
        if (node->data.create_transform.transform_groups) {
            print_indent(indent + 1); printf("GROUPS:\n");
            print_list(node->data.create_transform.transform_groups, indent + 2);
        }
        break;
    case AST_DROP_TRANSFORM:
        printf(": %s%s\n",
               node->data.drop_transform.drop_all ? "ALL" :
               (node->data.drop_transform.group_name ? node->data.drop_transform.group_name : "(anon)"),
               node->data.drop_transform.cascade ? " CASCADE" : " RESTRICT");
        if (node->data.drop_transform.type_name) {
            print_indent(indent + 1); printf("FOR TYPE:\n");
            ast_print(node->data.drop_transform.type_name, indent + 2);
        }
        break;
    case AST_TRANSFORM_GROUP:
        printf(": %s\n", node->data.transform_group.group_name ? node->data.transform_group.group_name : "(anon)");
        if (node->data.transform_group.elements) {
            print_list(node->data.transform_group.elements, indent + 1);
        }
        break;
    case AST_TRANSFORM_ELEMENT:
        printf(": %s\n", node->data.transform_element.to_sql ? "TO SQL" : "FROM SQL");
        if (node->data.transform_element.routine) {
            print_indent(indent + 1); printf("WITH:\n");
            ast_print(node->data.transform_element.routine, indent + 2);
        }
        break;
    case AST_FREE_LOCATOR:
        printf(":\n");
        if (node->data.locator_stmt.locators) {
            print_list(node->data.locator_stmt.locators, indent + 1);
        }
        break;
    case AST_HOLD_LOCATOR:
        printf(":\n");
        if (node->data.locator_stmt.locators) {
            print_list(node->data.locator_stmt.locators, indent + 1);
        }
        break;
    case AST_PARAM_DECL:
        printf(": %s %s\n", node->data.param_decl.mode ? node->data.param_decl.mode : "IN",
               node->data.param_decl.name);
        if (node->data.param_decl.data_type) {
            ast_print(node->data.param_decl.data_type, indent + 1);
        }
        break;
    case AST_CALL:
        printf("\n");
        if (node->data.call_stmt.routine_name) {
            print_indent(indent + 1); printf("ROUTINE:\n");
            ast_print(node->data.call_stmt.routine_name, indent + 2);
        }
        if (node->data.call_stmt.args) {
            print_indent(indent + 1); printf("ARGS:\n");
            print_list(node->data.call_stmt.args, indent + 2);
        }
        break;
    case AST_RETURN_STMT:
        printf("\n");
        if (node->data.return_stmt.expr) {
            ast_print(node->data.return_stmt.expr, indent + 1);
        }
        break;
    case AST_IF_STMT:
        printf("\n");
        if (node->data.if_stmt.condition) {
            print_indent(indent + 1); printf("CONDITION:\n");
            ast_print(node->data.if_stmt.condition, indent + 2);
        }
        if (node->data.if_stmt.then_body) {
            print_indent(indent + 1); printf("THEN:\n");
            ast_print(node->data.if_stmt.then_body, indent + 2);
        }
        if (node->data.if_stmt.elseif_clauses) {
            print_list(node->data.if_stmt.elseif_clauses, indent + 1);
        }
        if (node->data.if_stmt.else_body) {
            print_indent(indent + 1); printf("ELSE:\n");
            ast_print(node->data.if_stmt.else_body, indent + 2);
        }
        break;
    case AST_ELSEIF_CLAUSE:
        printf("\n");
        if (node->data.elseif_clause.condition) {
            print_indent(indent + 1); printf("CONDITION:\n");
            ast_print(node->data.elseif_clause.condition, indent + 2);
        }
        if (node->data.elseif_clause.body) {
            print_indent(indent + 1); printf("BODY:\n");
            ast_print(node->data.elseif_clause.body, indent + 2);
        }
        break;
    case AST_LOOP_STMT:
        printf(": %s\n", node->data.loop_stmt.label ? node->data.loop_stmt.label : "(unlabeled)");
        if (node->data.loop_stmt.body) {
            ast_print(node->data.loop_stmt.body, indent + 1);
        }
        break;
    case AST_WHILE_STMT:
        printf(": %s\n", node->data.while_stmt.label ? node->data.while_stmt.label : "(unlabeled)");
        if (node->data.while_stmt.condition) {
            print_indent(indent + 1); printf("CONDITION:\n");
            ast_print(node->data.while_stmt.condition, indent + 2);
        }
        if (node->data.while_stmt.body) {
            print_indent(indent + 1); printf("BODY:\n");
            ast_print(node->data.while_stmt.body, indent + 2);
        }
        break;
    case AST_REPEAT_STMT:
        printf(": %s\n", node->data.repeat_stmt.label ? node->data.repeat_stmt.label : "(unlabeled)");
        if (node->data.repeat_stmt.body) {
            print_indent(indent + 1); printf("BODY:\n");
            ast_print(node->data.repeat_stmt.body, indent + 2);
        }
        if (node->data.repeat_stmt.condition) {
            print_indent(indent + 1); printf("UNTIL:\n");
            ast_print(node->data.repeat_stmt.condition, indent + 2);
        }
        break;
    case AST_LEAVE_STMT:
        printf(": %s\n", node->data.leave_stmt.label);
        break;
    case AST_ITERATE_STMT:
        printf(": %s\n", node->data.iterate_stmt.label);
        break;
    case AST_DECLARE_HANDLER:
        printf(": %s\n", node->data.declare_handler.handler_type);
        if (node->data.declare_handler.action) {
            print_indent(indent + 1); printf("ACTION:\n");
            ast_print(node->data.declare_handler.action, indent + 2);
        }
        break;
    case AST_SIGNAL_STMT:
        if (node->data.signal_stmt.sqlstate) {
            printf(": SQLSTATE '%s'\n", node->data.signal_stmt.sqlstate);
        } else if (node->data.signal_stmt.condition_name) {
            printf(": %s\n", node->data.signal_stmt.condition_name);
        } else {
            printf("\n");
        }
        break;
    case AST_RESIGNAL_STMT:
        if (node->data.resignal_stmt.sqlstate) {
            printf(": SQLSTATE '%s'\n", node->data.resignal_stmt.sqlstate);
        } else if (node->data.resignal_stmt.condition_name) {
            printf(": %s\n", node->data.resignal_stmt.condition_name);
        } else {
            printf("\n");
        }
        break;
    case AST_WINDOW_FUNC:
        printf(": %s\n", node->data.window_func.func_name ? node->data.window_func.func_name : "(aggregate)");
        if (node->data.window_func.args) print_list(node->data.window_func.args, indent + 1);
        if (node->data.window_func.filter) ast_print(node->data.window_func.filter, indent + 1);
        if (node->data.window_func.window_spec) ast_print(node->data.window_func.window_spec, indent + 1);
        break;
    case AST_WINDOW_SPEC:
        if (node->data.window_spec.window_name) {
            printf(": %s\n", node->data.window_spec.window_name);
        } else {
            printf("\n");
        }
        if (node->data.window_spec.partition) ast_print(node->data.window_spec.partition, indent + 1);
        if (node->data.window_spec.order_by) ast_print(node->data.window_spec.order_by, indent + 1);
        if (node->data.window_spec.frame) ast_print(node->data.window_spec.frame, indent + 1);
        break;
    case AST_PARTITION_BY:
        printf("\n");
        if (node->data.partition_by.exprs) print_list(node->data.partition_by.exprs, indent + 1);
        break;
    case AST_FRAME_CLAUSE:
        printf(": %s\n", node->data.frame_clause.units ? node->data.frame_clause.units : "");
        if (node->data.frame_clause.start_bound) ast_print(node->data.frame_clause.start_bound, indent + 1);
        if (node->data.frame_clause.end_bound) ast_print(node->data.frame_clause.end_bound, indent + 1);
        break;
    case AST_FRAME_BOUND:
        printf(": %s\n", node->data.frame_bound.bound_type ? node->data.frame_bound.bound_type : "");
        if (node->data.frame_bound.offset) ast_print(node->data.frame_bound.offset, indent + 1);
        break;
    case AST_WINDOW_DEF:
        printf(": %s\n", node->data.window_def.name ? node->data.window_def.name : "");
        if (node->data.window_def.window_spec) ast_print(node->data.window_def.window_spec, indent + 1);
        break;
    case AST_COMMIT:
        printf("%s\n", node->data.commit.and_chain ? " AND CHAIN" : "");
        break;
    case AST_ROLLBACK:
        printf("%s\n", node->data.rollback.and_chain ? " AND CHAIN" : "");
        if (node->data.rollback.savepoint_name) {
            print_indent(indent + 1); printf("TO SAVEPOINT %s\n", node->data.rollback.savepoint_name);
        }
        break;
    case AST_SAVEPOINT:
    case AST_RELEASE_SAVEPOINT:
        printf(": %s\n", node->data.savepoint.savepoint_name ? node->data.savepoint.savepoint_name : "");
        break;
    case AST_START_TRANSACTION:
        printf("\n");
        break;
    case AST_SET_TRANSACTION:
        printf("%s", node->data.set_transaction.is_local ? " LOCAL" : "");
        if (node->data.set_transaction.has_isolation_level) {
            printf(" %s", isolation_level_name(node->data.set_transaction.isolation_level));
        }
        if (node->data.set_transaction.has_access_mode) {
            printf(" %s", tx_access_mode_name(node->data.set_transaction.access_mode));
        }
        printf("\n");
        if (node->data.set_transaction.diagnostics_size) {
            print_indent(indent + 1); printf("DIAGNOSTICS SIZE:\n");
            ast_print(node->data.set_transaction.diagnostics_size, indent + 2);
        }
        break;
    case AST_CONNECT:
        if (node->data.connect_stmt.is_default) {
            printf(": DEFAULT\n");
        } else {
            printf(": %s", node->data.connect_stmt.server ? node->data.connect_stmt.server : "");
            if (node->data.connect_stmt.connection_name) {
                printf(" AS %s", node->data.connect_stmt.connection_name);
            }
            if (node->data.connect_stmt.username) {
                printf(" USER %s", node->data.connect_stmt.username);
            }
            printf("\n");
        }
        break;
    case AST_DISCONNECT:
        if (node->data.disconnect_stmt.is_all) {
            printf(": ALL\n");
        } else if (node->data.disconnect_stmt.is_current) {
            printf(": CURRENT\n");
        } else if (node->data.disconnect_stmt.is_default) {
            printf(": DEFAULT\n");
        } else {
            printf(": %s\n", node->data.disconnect_stmt.connection_name ? node->data.disconnect_stmt.connection_name : "");
        }
        break;
    case AST_SET_CONNECTION:
        if (node->data.set_connection.is_default) {
            printf(": DEFAULT\n");
        } else {
            printf(": %s\n", node->data.set_connection.connection_name ? node->data.set_connection.connection_name : "");
        }
        break;
    case AST_SET_SCHEMA:
        printf(": %s\n", node->data.set_schema.value ? node->data.set_schema.value : "");
        break;
    case AST_SET_CATALOG:
        printf(": %s\n", node->data.set_catalog.value ? node->data.set_catalog.value : "");
        break;
    case AST_SET_ROLE:
        if (node->data.set_role.is_none) {
            printf(": NONE\n");
        } else {
            printf(": %s\n", node->data.set_role.role_name ? node->data.set_role.role_name : "");
        }
        break;
    case AST_SET_TIME_ZONE:
        if (node->data.set_time_zone.is_local) {
            printf(": LOCAL\n");
        } else {
            printf("\n");
            if (node->data.set_time_zone.interval_expr) {
                ast_print(node->data.set_time_zone.interval_expr, indent + 1);
            }
        }
        break;
    case AST_SET_NAMES:
        printf(": %s\n", node->data.set_names.value ? node->data.set_names.value : "");
        break;
    case AST_SET_PATH:
        printf(": %s\n", node->data.set_path.value ? node->data.set_path.value : "");
        break;
    case AST_SET_SESSION_AUTHORIZATION:
        printf(": %s\n", node->data.set_session_auth.value ? node->data.set_session_auth.value : "");
        break;
    case AST_SET_CONSTRAINTS:
        printf(": %s %s\n",
               node->data.set_constraints.is_all ? "ALL" : "",
               node->data.set_constraints.is_deferred ? "DEFERRED" : "IMMEDIATE");
        if (!node->data.set_constraints.is_all && node->data.set_constraints.constraint_names) {
            print_list(node->data.set_constraints.constraint_names, indent + 1);
        }
        break;
    case AST_FOR_STMT:
        printf("\n");
        if (node->data.for_stmt.label) {
            print_indent(indent + 1); printf("label: %s\n", node->data.for_stmt.label);
        }
        print_indent(indent + 1); printf("loop_var: %s\n", node->data.for_stmt.loop_var);
        if (node->data.for_stmt.cursor_name) {
            print_indent(indent + 1); printf("cursor: %s", node->data.for_stmt.cursor_name);
            if (node->data.for_stmt.is_insensitive) printf(" INSENSITIVE");
            if (node->data.for_stmt.is_sensitive) printf(" SENSITIVE");
            printf("\n");
        }
        print_indent(indent + 1); printf("query:\n");
        ast_print(node->data.for_stmt.query, indent + 2);
        print_indent(indent + 1); printf("body:\n");
        ast_print(node->data.for_stmt.body, indent + 2);
        break;
    case AST_CASE_STMT:
        printf(": %s\n", node->data.case_stmt.is_simple ? "SIMPLE" : "SEARCHED");
        if (node->data.case_stmt.is_simple && node->data.case_stmt.operand) {
            print_indent(indent + 1); printf("operand:\n");
            ast_print(node->data.case_stmt.operand, indent + 2);
        }
        print_indent(indent + 1); printf("when_clauses:\n");
        print_list(node->data.case_stmt.when_clauses, indent + 2);
        if (node->data.case_stmt.else_body) {
            print_indent(indent + 1); printf("else:\n");
            ast_print(node->data.case_stmt.else_body, indent + 2);
        }
        break;
    case AST_DECLARE_VAR:
        printf(": %s\n", node->data.declare_var.name ? node->data.declare_var.name : "");
        ast_print(node->data.declare_var.data_type, indent + 1);
        if (node->data.declare_var.default_val) {
            print_indent(indent + 1); printf("default:\n");
            ast_print(node->data.declare_var.default_val, indent + 2);
        }
        break;
    case AST_SET_VAR:
        printf(": %s\n", node->data.set_var.name ? node->data.set_var.name : "");
        ast_print(node->data.set_var.value, indent + 1);
        break;
    case AST_SCRIPT:
    case AST_STMT_LIST:
        printf("\n");
        print_list(node->data.stmt_list.stmts, indent + 1);
        break;
    case AST_EMPTY_STMT:
        printf("\n");
        break;
    }
}

static void print_list(AstList *list, int indent) {
    if (!list) return;
    for (int i = 0; i < list->count; i++) {
        ast_print(list->items[i], indent);
    }
}

/* ========== Graphviz DOT Printer ========== */

static void dot_print_escaped(const char *s) {
    if (!s) return;
    for (const char *p = s; *p; p++) {
        if (*p == '"' || *p == '\\') {
            putchar('\\');
            putchar(*p);
        } else if (*p == '\n') {
            fputs("\\n", stdout);
        } else if (*p == '\r') {
            fputs("\\r", stdout);
        } else if (*p == '\t') {
            fputs("\\t", stdout);
        } else {
            putchar(*p);
        }
    }
}

static int dot_emit(const AstNode *node, int *counter);

static void dot_edge(int parent, const AstNode *child, const char *label,
                     int *counter) {
    if (!child) return;
    int cid = dot_emit(child, counter);
    if (label && label[0]) {
        printf("  n%d -> n%d [label=\"", parent, cid);
        dot_print_escaped(label);
        printf("\"];\n");
    } else {
        printf("  n%d -> n%d;\n", parent, cid);
    }
}

static void dot_list(int parent, const AstList *list, const char *label,
                     int *counter) {
    if (!list) return;
    for (int i = 0; i < list->count; i++) {
        dot_edge(parent, list->items[i], label, counter);
    }
}

static int dot_emit(const AstNode *node, int *counter) {
    int id = (*counter)++;
    printf("  n%d [label=\"%s", id, ast_kind_name(node->kind));

    /* Optional scalar detail on the node label */
    switch (node->kind) {
    case AST_INT_LIT:
        printf("\\n%lld", node->data.int_val);
        break;
    case AST_DECIMAL_LIT:
        printf("\\n%g", node->data.decimal_val);
        break;
    case AST_STRING_LIT:
    case AST_DATE_LIT:
    case AST_TIME_LIT:
    case AST_TIMESTAMP_LIT:
    case AST_INTERVAL_LIT:
    case AST_BIT_LIT:
    case AST_HEX_LIT:
        printf("\\n'");
        dot_print_escaped(node->data.str_val ? node->data.str_val : "");
        printf("'");
        break;
    case AST_BOOL_LIT:
        printf("\\n%s", node->data.bool_val ? "TRUE" : "FALSE");
        break;
    case AST_IDENT:
    case AST_CONSTRAINT_NAME:
        printf("\\n");
        dot_print_escaped(node->data.ident.name ? node->data.ident.name : "");
        break;
    case AST_BINOP:
        printf("\\n");
        dot_print_escaped(op_name(node->data.binop.op));
        break;
    case AST_UNARYOP:
        printf("\\n");
        dot_print_escaped(op_name(node->data.unaryop.op));
        break;
    case AST_FUNC_CALL:
        printf("\\n");
        dot_print_escaped(node->data.func_call.name ? node->data.func_call.name : "");
        break;
    case AST_AGGREGATE:
        printf("\\n%s%s",
               node->data.aggregate.is_distinct ? "DISTINCT " : "",
               aggregate_name(node->data.aggregate.agg_type));
        break;
    case AST_JOIN:
        printf("\\n%s", join_type_name(node->data.join.join_type));
        break;
    case AST_SET_OP:
        printf("\\n%s%s", setop_name(node->data.set_op.op_type),
               node->data.set_op.is_all ? " ALL" : "");
        break;
    case AST_DATA_TYPE:
        printf("\\n%s", datatype_name(node->data.data_type.type_kind));
        break;
    case AST_CTE:
        if (node->data.cte.name) {
            printf("\\n");
            dot_print_escaped(node->data.cte.name);
        }
        break;
    case AST_SELECT_ITEM:
        if (node->data.select_item.alias) {
            printf("\\nAS ");
            dot_print_escaped(node->data.select_item.alias);
        }
        break;
    case AST_TABLE_REF:
        if (node->data.table_ref.alias) {
            printf("\\nAS ");
            dot_print_escaped(node->data.table_ref.alias);
        }
        break;
    case AST_COLUMN_DEF:
        if (node->data.column_def.name) {
            printf("\\n");
            dot_print_escaped(node->data.column_def.name);
        }
        break;
    case AST_CREATE_PROCEDURE:
        if (node->data.create_procedure.name) {
            printf("\\n");
            dot_print_escaped(node->data.create_procedure.name);
        }
        break;
    case AST_CREATE_FUNCTION:
        if (node->data.create_function.name) {
            printf("\\n");
            dot_print_escaped(node->data.create_function.name);
        }
        break;
    case AST_DECLARE_VAR:
        if (node->data.declare_var.name) {
            printf("\\n");
            dot_print_escaped(node->data.declare_var.name);
        }
        break;
    case AST_SET_VAR:
        if (node->data.set_var.name) {
            printf("\\n");
            dot_print_escaped(node->data.set_var.name);
        }
        break;
    default:
        break;
    }
    printf("\"];\n");

    /* Exhaustive child traversal */
    switch (node->kind) {
    case AST_INT_LIT:
    case AST_DECIMAL_LIT:
    case AST_STRING_LIT:
    case AST_BOOL_LIT:
    case AST_NULL_LIT:
    case AST_DATE_LIT:
    case AST_TIME_LIT:
    case AST_TIMESTAMP_LIT:
    case AST_INTERVAL_LIT:
    case AST_BIT_LIT:
    case AST_HEX_LIT:
    case AST_PARAM_MARKER:
    case AST_IDENT:
    case AST_STAR:
    case AST_DEFAULT_VALUES:
    case AST_INTERVAL_QUAL:
    case AST_NOT_NULL_CONSTRAINT:
    case AST_CONSTRAINT_NAME:
    case AST_CREATE_SCHEMA:
    case AST_DROP_SCHEMA:
    case AST_DROP_DOMAIN:
    case AST_CREATE_CHARSET:
    case AST_DROP_CHARSET:
    case AST_CREATE_COLLATION:
    case AST_DROP_COLLATION:
    case AST_CREATE_TRANSLATION:
    case AST_DROP_TRANSLATION:
    case AST_DIAGNOSTICS_ITEM:
    case AST_ALLOCATE_CURSOR:
    case AST_OPEN_CURSOR:
    case AST_CLOSE_CURSOR:
    case AST_CREATE_ROLE:
    case AST_DROP_ROLE:
    case AST_DROP_TRIGGER:
    case AST_DROP_PROCEDURE:
    case AST_DROP_FUNCTION:
    case AST_CREATE_ORDERING:
    case AST_DROP_ORDERING:
    case AST_REF_TYPE:
    case AST_DROP_MODULE:
    case AST_DEALLOCATE_PREPARE:
    case AST_DESCRIBE:
    case AST_DEALLOCATE_DESCRIPTOR:
    case AST_LEAVE_STMT:
    case AST_ITERATE_STMT:
    case AST_SIGNAL_STMT:
    case AST_RESIGNAL_STMT:
    case AST_COMMIT:
    case AST_ROLLBACK:
    case AST_SAVEPOINT:
    case AST_RELEASE_SAVEPOINT:
    case AST_START_TRANSACTION:
    case AST_CONNECT:
    case AST_DISCONNECT:
    case AST_SET_CONNECTION:
    case AST_SET_SCHEMA:
    case AST_SET_CATALOG:
    case AST_SET_ROLE:
    case AST_SET_NAMES:
    case AST_SET_PATH:
    case AST_SET_SESSION_AUTHORIZATION:
    case AST_EMPTY_STMT:
        break;
    case AST_QUALIFIED_NAME:
    case AST_COLUMN_REF:
    case AST_QUALIFIED_STAR:
        dot_list(id, node->data.qualified_name.parts, "", counter);
        break;
    case AST_BINOP:
        dot_edge(id, node->data.binop.left, "L", counter);
        dot_edge(id, node->data.binop.right, "R", counter);
        break;
    case AST_UNARYOP:
        dot_edge(id, node->data.unaryop.operand, "", counter);
        break;
    case AST_BETWEEN:
    case AST_NOT_BETWEEN:
        dot_edge(id, node->data.between.expr, "expr", counter);
        dot_edge(id, node->data.between.low, "low", counter);
        dot_edge(id, node->data.between.high, "high", counter);
        break;
    case AST_IN_LIST:
    case AST_NOT_IN_LIST:
        dot_edge(id, node->data.in_list.expr, "expr", counter);
        dot_list(id, node->data.in_list.values, "val", counter);
        break;
    case AST_IN_SUBQUERY:
    case AST_NOT_IN_SUBQUERY:
        dot_edge(id, node->data.in_subquery.expr, "expr", counter);
        dot_edge(id, node->data.in_subquery.subquery, "subquery", counter);
        break;
    case AST_LIKE:
    case AST_NOT_LIKE:
    case AST_SIMILAR_TO:
    case AST_NOT_SIMILAR_TO:
        dot_edge(id, node->data.like.expr, "expr", counter);
        dot_edge(id, node->data.like.pattern, "pattern", counter);
        dot_edge(id, node->data.like.escape, "escape", counter);
        break;
    case AST_IS_NULL:
    case AST_IS_NOT_NULL:
    case AST_IS_TRUE:
    case AST_IS_FALSE:
    case AST_IS_UNKNOWN:
    case AST_IS_NOT_TRUE:
    case AST_IS_NOT_FALSE:
    case AST_IS_NOT_UNKNOWN:
    case AST_UPPER:
    case AST_LOWER:
    case AST_CHAR_LENGTH:
    case AST_OCTET_LENGTH:
    case AST_BIT_LENGTH:
    case AST_CARDINALITY:
        dot_edge(id, node->data.is_pred.expr, "", counter);
        break;
    case AST_EXISTS:
    case AST_UNIQUE_PRED:
        dot_edge(id, node->data.exists_pred.subquery, "", counter);
        break;
    case AST_OVERLAPS:
    case AST_IS_DISTINCT_FROM:
    case AST_IS_NOT_DISTINCT_FROM:
        dot_edge(id, node->data.overlaps.left, "L", counter);
        dot_edge(id, node->data.overlaps.right, "R", counter);
        break;
    case AST_QUANTIFIED_COMP:
        dot_edge(id, node->data.quant_comp.left, "L", counter);
        dot_edge(id, node->data.quant_comp.subquery, "R", counter);
        break;
    case AST_IS_OF:
    case AST_IS_NOT_OF:
        dot_edge(id, node->data.is_of.expr, "expr", counter);
        dot_list(id, node->data.is_of.type_list, "type", counter);
        break;
    case AST_TREAT:
        dot_edge(id, node->data.treat.expr, "expr", counter);
        dot_edge(id, node->data.treat.target_type, "type", counter);
        break;
    case AST_SPECIFICTYPE:
        dot_edge(id, node->data.specifictype.expr, "", counter);
        break;
    case AST_MATCH_PRED:
        dot_edge(id, node->data.match_pred.row_expr, "row", counter);
        dot_edge(id, node->data.match_pred.subquery, "subquery", counter);
        break;
    case AST_CASE_SIMPLE:
        dot_edge(id, node->data.case_simple.operand, "operand", counter);
        dot_list(id, node->data.case_simple.when_clauses, "when", counter);
        dot_edge(id, node->data.case_simple.else_result, "else", counter);
        break;
    case AST_CASE_SEARCHED:
        dot_list(id, node->data.case_searched.when_clauses, "when", counter);
        dot_edge(id, node->data.case_searched.else_result, "else", counter);
        break;
    case AST_WHEN_CLAUSE:
        dot_edge(id, node->data.when_clause.when_expr, "when", counter);
        dot_edge(id, node->data.when_clause.then_result, "then", counter);
        break;
    case AST_FUNC_CALL:
        dot_list(id, node->data.func_call.args, "arg", counter);
        break;
    case AST_AGGREGATE:
        dot_edge(id, node->data.aggregate.expr, "", counter);
        break;
    case AST_CAST:
        dot_edge(id, node->data.cast.expr, "expr", counter);
        dot_edge(id, node->data.cast.data_type, "type", counter);
        break;
    case AST_COALESCE:
        dot_list(id, node->data.coalesce.args, "arg", counter);
        break;
    case AST_NULLIF:
        dot_edge(id, node->data.nullif.expr1, "a", counter);
        dot_edge(id, node->data.nullif.expr2, "b", counter);
        break;
    case AST_EXTRACT:
        dot_edge(id, node->data.extract.source, "", counter);
        break;
    case AST_SUBSTRING:
        dot_edge(id, node->data.substring.str, "str", counter);
        dot_edge(id, node->data.substring.start, "from", counter);
        dot_edge(id, node->data.substring.length, "for", counter);
        break;
    case AST_TRIM:
        dot_edge(id, node->data.trim.trim_char, "char", counter);
        dot_edge(id, node->data.trim.source, "from", counter);
        break;
    case AST_POSITION:
        dot_edge(id, node->data.position.search, "search", counter);
        dot_edge(id, node->data.position.source, "in", counter);
        break;
    case AST_MOD_FUNC:
        dot_edge(id, node->data.mod_func.dividend, "a", counter);
        dot_edge(id, node->data.mod_func.divisor, "b", counter);
        break;
    case AST_OVERLAY:
        dot_edge(id, node->data.overlay.str, "str", counter);
        dot_edge(id, node->data.overlay.placement, "placing", counter);
        dot_edge(id, node->data.overlay.start, "from", counter);
        dot_edge(id, node->data.overlay.length, "for", counter);
        break;
    case AST_CONVERT:
        dot_edge(id, node->data.convert_func.expr, "", counter);
        break;
    case AST_TRANSLATE:
        dot_edge(id, node->data.translate_func.expr, "", counter);
        break;
    case AST_COLLATE:
        dot_edge(id, node->data.collate_expr.expr, "", counter);
        break;
    case AST_AT_TIME_ZONE:
        dot_edge(id, node->data.at_time_zone.expr, "expr", counter);
        dot_edge(id, node->data.at_time_zone.time_zone, "zone", counter);
        break;
    case AST_AT_LOCAL:
        dot_edge(id, node->data.at_local.expr, "", counter);
        break;
    case AST_SUBQUERY:
    case AST_SCALAR_SUBQUERY:
        dot_edge(id, node->data.subquery.query, "", counter);
        break;
    case AST_QUERY:
        dot_edge(id, node->data.query.with_clause, "with", counter);
        dot_edge(id, node->data.query.body, "body", counter);
        dot_edge(id, node->data.query.order_by, "order", counter);
        break;
    case AST_SELECT:
        dot_list(id, node->data.select_stmt.items, "item", counter);
        dot_list(id, node->data.select_stmt.into_targets, "into", counter);
        dot_edge(id, node->data.select_stmt.from, "from", counter);
        dot_edge(id, node->data.select_stmt.where, "where", counter);
        dot_edge(id, node->data.select_stmt.group_by, "group", counter);
        dot_edge(id, node->data.select_stmt.having, "having", counter);
        dot_list(id, node->data.select_stmt.window_defs, "window", counter);
        break;
    case AST_SELECT_ITEM:
        dot_edge(id, node->data.select_item.expr, "", counter);
        break;
    case AST_FROM:
        dot_list(id, node->data.from_clause.tables, "", counter);
        break;
    case AST_TABLE_REF:
        dot_edge(id, node->data.table_ref.table, "table", counter);
        dot_list(id, node->data.table_ref.column_aliases, "col", counter);
        break;
    case AST_DERIVED_TABLE:
        dot_edge(id, node->data.derived_table.subquery, "query", counter);
        dot_list(id, node->data.derived_table.column_aliases, "col", counter);
        break;
    case AST_LATERAL:
        dot_edge(id, node->data.lateral.subquery, "", counter);
        break;
    case AST_JOIN:
        dot_edge(id, node->data.join.left, "L", counter);
        dot_edge(id, node->data.join.right, "R", counter);
        dot_edge(id, node->data.join.condition, "cond", counter);
        break;
    case AST_JOIN_USING:
        dot_list(id, node->data.join_using.columns, "", counter);
        break;
    case AST_JOIN_ON:
    case AST_WHERE:
    case AST_HAVING:
        dot_edge(id, node->data.where_clause.condition, "", counter);
        break;
    case AST_GROUP_BY:
        dot_list(id, node->data.group_by.items, "", counter);
        break;
    case AST_GROUPING_ELEM:
        dot_list(id, node->data.grouping_elem.columns, "", counter);
        break;
    case AST_ORDER_BY:
        dot_list(id, node->data.order_by.specs, "", counter);
        break;
    case AST_SORT_SPEC:
        dot_edge(id, node->data.sort_spec.expr, "", counter);
        break;
    case AST_WITH:
        dot_list(id, node->data.with_clause.ctes, "", counter);
        break;
    case AST_CTE:
        dot_list(id, node->data.cte.column_names, "col", counter);
        dot_edge(id, node->data.cte.query, "query", counter);
        dot_edge(id, node->data.cte.search_clause, "search", counter);
        dot_edge(id, node->data.cte.cycle_clause, "cycle", counter);
        break;
    case AST_SEARCH_CLAUSE:
        dot_list(id, node->data.search_clause.sort_list, "by", counter);
        break;
    case AST_CYCLE_CLAUSE:
        dot_list(id, node->data.cycle_clause.columns, "col", counter);
        dot_edge(id, node->data.cycle_clause.mark_val, "mark", counter);
        dot_edge(id, node->data.cycle_clause.default_val, "default", counter);
        break;
    case AST_SET_OP:
        dot_edge(id, node->data.set_op.left, "L", counter);
        dot_edge(id, node->data.set_op.right, "R", counter);
        dot_list(id, node->data.set_op.corresponding_columns, "by", counter);
        break;
    case AST_VALUES:
        dot_list(id, node->data.values.rows, "", counter);
        break;
    case AST_ROW:
        dot_list(id, node->data.row.exprs, "", counter);
        break;
    case AST_INSERT:
        dot_edge(id, node->data.insert_stmt.table, "table", counter);
        dot_list(id, node->data.insert_stmt.columns, "col", counter);
        dot_edge(id, node->data.insert_stmt.source, "source", counter);
        break;
    case AST_UPDATE:
        dot_edge(id, node->data.update_stmt.table, "table", counter);
        dot_list(id, node->data.update_stmt.set_clauses, "set", counter);
        dot_edge(id, node->data.update_stmt.where, "where", counter);
        break;
    case AST_SET_CLAUSE:
        dot_edge(id, node->data.set_clause.column, "col", counter);
        dot_edge(id, node->data.set_clause.value, "val", counter);
        break;
    case AST_DELETE:
        dot_edge(id, node->data.delete_stmt.table, "table", counter);
        dot_edge(id, node->data.delete_stmt.where, "where", counter);
        break;
    case AST_CREATE_TABLE:
        dot_edge(id, node->data.create_table.name, "name", counter);
        dot_list(id, node->data.create_table.elements, "elem", counter);
        break;
    case AST_COLUMN_DEF:
        dot_edge(id, node->data.column_def.data_type, "type", counter);
        dot_list(id, node->data.column_def.constraints, "cons", counter);
        break;
    case AST_DATA_TYPE:
        dot_edge(id, node->data.data_type.interval_qual, "qual", counter);
        dot_edge(id, node->data.data_type.element_type, "elem", counter);
        break;
    case AST_DEFAULT_CLAUSE:
        dot_edge(id, node->data.default_clause.value, "", counter);
        break;
    case AST_PRIMARY_KEY:
    case AST_UNIQUE_CONSTRAINT:
        dot_list(id, node->data.pk_constraint.columns, "", counter);
        break;
    case AST_FOREIGN_KEY:
    case AST_REFERENCES:
        dot_list(id, node->data.fk_constraint.columns, "col", counter);
        dot_edge(id, node->data.fk_constraint.ref_table, "ref", counter);
        dot_list(id, node->data.fk_constraint.ref_columns, "ref_col", counter);
        break;
    case AST_CHECK_CONSTRAINT:
        dot_edge(id, node->data.check_constraint.condition, "", counter);
        break;
    case AST_TABLE_CONSTRAINT:
        dot_edge(id, node->data.table_constraint.constraint, "", counter);
        break;
    case AST_CREATE_VIEW:
        dot_edge(id, node->data.create_view.name, "name", counter);
        dot_list(id, node->data.create_view.columns, "col", counter);
        dot_edge(id, node->data.create_view.query, "query", counter);
        break;
    case AST_DROP_TABLE:
    case AST_DROP_VIEW:
    case AST_DROP_INDEX:
        dot_edge(id, node->data.drop_stmt.name, "", counter);
        break;
    case AST_CREATE_INDEX:
        dot_edge(id, node->data.create_index.table, "table", counter);
        dot_list(id, node->data.create_index.columns, "col", counter);
        break;
    case AST_ALTER_TABLE:
        dot_edge(id, node->data.alter_table.table, "table", counter);
        dot_list(id, node->data.alter_table.actions, "act", counter);
        break;
    case AST_ALTER_ACTION:
        dot_edge(id, node->data.alter_action.target, "target", counter);
        dot_edge(id, node->data.alter_action.value, "val", counter);
        break;
    case AST_CREATE_DOMAIN:
        dot_edge(id, node->data.create_domain.data_type, "type", counter);
        dot_edge(id, node->data.create_domain.default_val, "default", counter);
        dot_edge(id, node->data.create_domain.check, "check", counter);
        break;
    case AST_ALTER_DOMAIN:
        dot_edge(id, node->data.alter_domain.value, "", counter);
        break;
    case AST_CREATE_TYPE:
        dot_edge(id, node->data.create_type.name, "name", counter);
        dot_edge(id, node->data.create_type.under_type, "under", counter);
        dot_list(id, node->data.create_type.attributes, "attr", counter);
        break;
    case AST_ATTRIBUTE_DEF:
        dot_edge(id, node->data.attribute_def.data_type, "type", counter);
        break;
    case AST_ALTER_TYPE:
        dot_edge(id, node->data.alter_type.type_name, "type", counter);
        dot_edge(id, node->data.alter_type.attr_def, "attr", counter);
        break;
    case AST_DROP_TYPE:
        dot_edge(id, node->data.drop_type.name, "", counter);
        break;
    case AST_CREATE_CAST:
        dot_edge(id, node->data.create_cast.source_type, "src", counter);
        dot_edge(id, node->data.create_cast.target_type, "dst", counter);
        dot_edge(id, node->data.create_cast.function_name, "fn", counter);
        break;
    case AST_DROP_CAST:
        dot_edge(id, node->data.drop_cast.source_type, "src", counter);
        dot_edge(id, node->data.drop_cast.target_type, "dst", counter);
        break;
    case AST_CREATE_ASSERTION:
        dot_edge(id, node->data.create_assertion.name, "name", counter);
        dot_edge(id, node->data.create_assertion.check_expr, "check", counter);
        break;
    case AST_DROP_ASSERTION:
        dot_edge(id, node->data.drop_assertion.name, "", counter);
        break;
    case AST_GET_DIAGNOSTICS:
        dot_edge(id, node->data.get_diagnostics.exception_number, "exc", counter);
        dot_list(id, node->data.get_diagnostics.items, "item", counter);
        break;
    case AST_DECLARE_CURSOR:
        dot_edge(id, node->data.declare_cursor.query, "query", counter);
        break;
    case AST_FETCH:
        dot_edge(id, node->data.fetch.offset, "offset", counter);
        dot_list(id, node->data.fetch.targets, "into", counter);
        break;
    case AST_GRANT:
        dot_list(id, node->data.grant.privileges, "priv", counter);
        dot_edge(id, node->data.grant.object_type, "type", counter);
        dot_edge(id, node->data.grant.object_name, "obj", counter);
        dot_list(id, node->data.grant.grantees, "to", counter);
        break;
    case AST_REVOKE:
        dot_list(id, node->data.revoke.privileges, "priv", counter);
        dot_edge(id, node->data.revoke.object_type, "type", counter);
        dot_edge(id, node->data.revoke.object_name, "obj", counter);
        dot_list(id, node->data.revoke.grantees, "from", counter);
        break;
    case AST_PRIVILEGE:
        dot_list(id, node->data.privilege.columns, "col", counter);
        break;
    case AST_CREATE_TRIGGER:
        dot_edge(id, node->data.create_trigger.table, "on", counter);
        dot_list(id, node->data.create_trigger.update_columns, "col", counter);
        dot_list(id, node->data.create_trigger.referencing, "ref", counter);
        dot_edge(id, node->data.create_trigger.when_condition, "when", counter);
        dot_edge(id, node->data.create_trigger.action, "action", counter);
        break;
    case AST_CREATE_PROCEDURE:
        dot_list(id, node->data.create_procedure.params, "param", counter);
        dot_list(id, node->data.create_procedure.characteristics, "char", counter);
        dot_edge(id, node->data.create_procedure.body, "body", counter);
        break;
    case AST_CREATE_FUNCTION:
        dot_list(id, node->data.create_function.params, "param", counter);
        dot_edge(id, node->data.create_function.return_type, "ret", counter);
        dot_list(id, node->data.create_function.characteristics, "char", counter);
        dot_edge(id, node->data.create_function.body, "body", counter);
        break;
    case AST_ALTER_ROUTINE:
        dot_list(id, node->data.alter_routine.characteristics, "char", counter);
        break;
    case AST_ROW_TYPE_DEF:
        dot_list(id, node->data.row_type.fields, "field", counter);
        break;
    case AST_DEREF:
        dot_edge(id, node->data.deref_func.expr, "", counter);
        break;
    case AST_METHOD_INVOCATION:
        dot_edge(id, node->data.method_invocation.object, "obj", counter);
        dot_list(id, node->data.method_invocation.args, "arg", counter);
        break;
    case AST_STATIC_METHOD:
        dot_list(id, node->data.static_method.args, "arg", counter);
        break;
    case AST_NEW:
        dot_list(id, node->data.new_expr.args, "arg", counter);
        break;
    case AST_DEREFERENCE_OP:
        dot_edge(id, node->data.dereference_op.expr, "", counter);
        break;
    case AST_ARRAY_SUBSCRIPT:
        dot_edge(id, node->data.array_subscript.array, "arr", counter);
        dot_edge(id, node->data.array_subscript.index, "idx", counter);
        break;
    case AST_ARRAY_CONSTRUCTOR:
        dot_list(id, node->data.array_constructor.elements, "", counter);
        break;
    case AST_UNNEST:
        dot_edge(id, node->data.unnest.collection, "", counter);
        break;
    case AST_PREPARE:
        dot_edge(id, node->data.prepare_stmt.sql_expr, "", counter);
        break;
    case AST_EXECUTE:
        dot_list(id, node->data.execute_stmt.into_targets, "into", counter);
        dot_list(id, node->data.execute_stmt.using_sources, "using", counter);
        break;
    case AST_EXECUTE_IMMEDIATE:
        dot_edge(id, node->data.execute_immediate.sql_expr, "sql", counter);
        dot_list(id, node->data.execute_immediate.into_targets, "into", counter);
        dot_list(id, node->data.execute_immediate.using_sources, "using", counter);
        break;
    case AST_ALLOCATE_DESCRIPTOR:
        dot_edge(id, node->data.allocate_descriptor.max_count, "max", counter);
        break;
    case AST_SET_DESCRIPTOR:
        dot_edge(id, node->data.set_descriptor.item_number, "item", counter);
        dot_list(id, node->data.set_descriptor.assignments, "set", counter);
        break;
    case AST_GET_DESCRIPTOR:
        dot_edge(id, node->data.get_descriptor.item_number, "item", counter);
        dot_list(id, node->data.get_descriptor.assignments, "get", counter);
        break;
    case AST_CREATE_MODULE:
        dot_edge(id, node->data.create_module.path_spec, "path", counter);
        dot_list(id, node->data.create_module.contents, "routine", counter);
        break;
    case AST_CREATE_TRANSFORM:
        dot_edge(id, node->data.create_transform.type_name, "type", counter);
        dot_list(id, node->data.create_transform.transform_groups, "grp", counter);
        break;
    case AST_DROP_TRANSFORM:
        dot_edge(id, node->data.drop_transform.type_name, "type", counter);
        break;
    case AST_TRANSFORM_GROUP:
        dot_list(id, node->data.transform_group.elements, "", counter);
        break;
    case AST_TRANSFORM_ELEMENT:
        dot_edge(id, node->data.transform_element.routine, "", counter);
        break;
    case AST_FREE_LOCATOR:
    case AST_HOLD_LOCATOR:
        dot_list(id, node->data.locator_stmt.locators, "", counter);
        break;
    case AST_PARAM_DECL:
        dot_edge(id, node->data.param_decl.data_type, "type", counter);
        break;
    case AST_CALL:
        dot_edge(id, node->data.call_stmt.routine_name, "routine", counter);
        dot_list(id, node->data.call_stmt.args, "arg", counter);
        break;
    case AST_RETURN_STMT:
        dot_edge(id, node->data.return_stmt.expr, "", counter);
        break;
    case AST_IF_STMT:
        dot_edge(id, node->data.if_stmt.condition, "cond", counter);
        dot_edge(id, node->data.if_stmt.then_body, "then", counter);
        dot_list(id, node->data.if_stmt.elseif_clauses, "elseif", counter);
        dot_edge(id, node->data.if_stmt.else_body, "else", counter);
        break;
    case AST_ELSEIF_CLAUSE:
        dot_edge(id, node->data.elseif_clause.condition, "cond", counter);
        dot_edge(id, node->data.elseif_clause.body, "body", counter);
        break;
    case AST_LOOP_STMT:
        dot_edge(id, node->data.loop_stmt.body, "body", counter);
        break;
    case AST_WHILE_STMT:
        dot_edge(id, node->data.while_stmt.condition, "cond", counter);
        dot_edge(id, node->data.while_stmt.body, "body", counter);
        break;
    case AST_REPEAT_STMT:
        dot_edge(id, node->data.repeat_stmt.body, "body", counter);
        dot_edge(id, node->data.repeat_stmt.condition, "until", counter);
        break;
    case AST_DECLARE_HANDLER:
        dot_list(id, node->data.declare_handler.conditions, "cond", counter);
        dot_edge(id, node->data.declare_handler.action, "action", counter);
        break;
    case AST_WINDOW_FUNC:
        dot_list(id, node->data.window_func.args, "arg", counter);
        dot_edge(id, node->data.window_func.filter, "filter", counter);
        dot_edge(id, node->data.window_func.window_spec, "over", counter);
        break;
    case AST_WINDOW_SPEC:
        dot_edge(id, node->data.window_spec.partition, "part", counter);
        dot_edge(id, node->data.window_spec.order_by, "order", counter);
        dot_edge(id, node->data.window_spec.frame, "frame", counter);
        break;
    case AST_PARTITION_BY:
        dot_list(id, node->data.partition_by.exprs, "", counter);
        break;
    case AST_FRAME_CLAUSE:
        dot_edge(id, node->data.frame_clause.start_bound, "start", counter);
        dot_edge(id, node->data.frame_clause.end_bound, "end", counter);
        break;
    case AST_FRAME_BOUND:
        dot_edge(id, node->data.frame_bound.offset, "", counter);
        break;
    case AST_WINDOW_DEF:
        dot_edge(id, node->data.window_def.window_spec, "", counter);
        break;
    case AST_SET_TRANSACTION:
        dot_edge(id, node->data.set_transaction.diagnostics_size, "diag", counter);
        break;
    case AST_SET_TIME_ZONE:
        dot_edge(id, node->data.set_time_zone.interval_expr, "", counter);
        break;
    case AST_SET_CONSTRAINTS:
        dot_list(id, node->data.set_constraints.constraint_names, "", counter);
        break;
    case AST_FOR_STMT:
        dot_edge(id, node->data.for_stmt.query, "query", counter);
        dot_edge(id, node->data.for_stmt.body, "body", counter);
        break;
    case AST_CASE_STMT:
        dot_edge(id, node->data.case_stmt.operand, "operand", counter);
        dot_list(id, node->data.case_stmt.when_clauses, "when", counter);
        dot_edge(id, node->data.case_stmt.else_body, "else", counter);
        break;
    case AST_DECLARE_VAR:
        dot_edge(id, node->data.declare_var.data_type, "type", counter);
        dot_edge(id, node->data.declare_var.default_val, "default", counter);
        break;
    case AST_SET_VAR:
        dot_edge(id, node->data.set_var.value, "val", counter);
        break;
    case AST_SCRIPT:
    case AST_STMT_LIST:
        dot_list(id, node->data.stmt_list.stmts, "", counter);
        break;
    }

    return id;
}

void ast_print_dot(AstNode *root) {
    printf("digraph AST {\n");
    printf("  node [shape=box, fontname=\"Helvetica\", fontsize=10];\n");
    if (root) {
        int counter = 0;
        dot_emit(root, &counter);
    }
    printf("}\n");
}
