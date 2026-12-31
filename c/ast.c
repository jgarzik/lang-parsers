/*
 * ast.c - C99 AST, scoped typedef symbol table, and printers
 */

#include <ctype.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include "ast.h"

/* ========== Allocation Helpers ========== */

static AstNode *alloc_node(AstKind kind) {
    AstNode *n = (AstNode *)calloc(1, sizeof(AstNode));
    if (!n) {
        fprintf(stderr, "Out of memory\n");
        exit(1);
    }
    n->kind = kind;
    n->lineno = lex_lineno;
    return n;
}

static char *dup_str(const char *s) {
    if (!s)
        return NULL;
    char *copy = strdup(s);
    if (!copy) {
        fprintf(stderr, "Out of memory\n");
        exit(1);
    }
    return copy;
}

/* ========== List Functions ========== */

AstList *ast_list_new(void) {
    AstList *l = (AstList *)calloc(1, sizeof(AstList));
    if (!l) {
        fprintf(stderr, "Out of memory\n");
        exit(1);
    }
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

void ast_list_append_list(AstList *list, AstList *other) {
    if (!list || !other)
        return;
    for (int i = 0; i < other->count; i++)
        ast_list_append(list, other->items[i]);
}

AstList *ast_list_single(AstNode *node) {
    AstList *l = ast_list_new();
    ast_list_append(l, node);
    return l;
}

void ast_list_free(AstList *list) {
    if (!list)
        return;
    for (int i = 0; i < list->count; i++)
        ast_free(list->items[i]);
    free(list->items);
    free(list);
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

AstNode *ast_char(int value) {
    AstNode *n = alloc_node(AST_CHAR);
    n->data.char_val = value;
    return n;
}

AstNode *ast_string(const char *value) {
    AstNode *n = alloc_node(AST_STRING);
    n->data.str_val = dup_str(value);
    return n;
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

AstNode *ast_assign_expr(Operator op, AstNode *left, AstNode *right) {
    AstNode *n = alloc_node(AST_ASSIGN);
    n->data.assign.op = op;
    n->data.assign.left = left;
    n->data.assign.right = right;
    return n;
}

AstNode *ast_call(AstNode *func, AstList *args) {
    AstNode *n = alloc_node(AST_CALL);
    n->data.call.func = func;
    n->data.call.args = args ? args : ast_list_new();
    return n;
}

AstNode *ast_subscript(AstNode *array, AstNode *index) {
    AstNode *n = alloc_node(AST_SUBSCRIPT);
    n->data.subscript.array = array;
    n->data.subscript.index = index;
    return n;
}

AstNode *ast_member(AstNode *obj, const char *member) {
    AstNode *n = alloc_node(AST_MEMBER);
    n->data.member.obj = obj;
    n->data.member.member = dup_str(member);
    return n;
}

AstNode *ast_ptrmember(AstNode *obj, const char *member) {
    AstNode *n = alloc_node(AST_PTRMEMBER);
    n->data.member.obj = obj;
    n->data.member.member = dup_str(member);
    return n;
}

AstNode *ast_ternary(AstNode *cond, AstNode *then_expr, AstNode *else_expr) {
    AstNode *n = alloc_node(AST_TERNARY);
    n->data.ternary.cond = cond;
    n->data.ternary.then_expr = then_expr;
    n->data.ternary.else_expr = else_expr;
    return n;
}

AstNode *ast_comma(AstNode *left, AstNode *right) {
    AstNode *n = alloc_node(AST_COMMA);
    n->data.comma.left = left;
    n->data.comma.right = right;
    return n;
}

AstNode *ast_cast(AstNode *type_name, AstNode *expr) {
    AstNode *n = alloc_node(AST_CAST);
    n->data.cast.type_name = type_name;
    n->data.cast.expr = expr;
    return n;
}

AstNode *ast_compound_literal(AstNode *type_name, AstNode *init_list) {
    AstNode *n = alloc_node(AST_COMPOUND_LITERAL);
    n->data.cast.type_name = type_name;
    n->data.cast.expr = init_list;
    return n;
}

AstNode *ast_sizeof_expr(AstNode *expr) {
    AstNode *n = alloc_node(AST_SIZEOF_EXPR);
    n->data.sizeof_op.operand = expr;
    return n;
}

AstNode *ast_sizeof_type(AstNode *type_name) {
    AstNode *n = alloc_node(AST_SIZEOF_TYPE);
    n->data.sizeof_op.operand = type_name;
    return n;
}

/* ========== Declaration Constructors ========== */

AstNode *ast_decl(AstList *specs, AstList *declarators) {
    AstNode *n = alloc_node(AST_DECL);
    n->data.decl.specs = specs ? specs : ast_list_new();
    n->data.decl.declarators = declarators ? declarators : ast_list_new();
    return n;
}

AstNode *ast_init_declarator(AstNode *declarator, AstNode *initializer) {
    AstNode *n = alloc_node(AST_INIT_DECLARATOR);
    n->data.init_decl.declarator = declarator;
    n->data.init_decl.initializer = initializer;
    return n;
}

AstNode *ast_pointer(int qualifiers, AstNode *pointee) {
    AstNode *n = alloc_node(AST_POINTER);
    n->data.pointer.qualifiers = qualifiers;
    n->data.pointer.pointee = pointee;
    return n;
}

AstNode *ast_array_decl(AstNode *declarator, AstNode *size,
                        bool has_static, int qualifiers, bool is_vla_star) {
    AstNode *n = alloc_node(AST_ARRAY_DECL);
    n->data.array_decl.declarator = declarator;
    n->data.array_decl.size = size;
    n->data.array_decl.has_static = has_static;
    n->data.array_decl.qualifiers = qualifiers;
    n->data.array_decl.is_vla_star = is_vla_star;
    return n;
}

AstNode *ast_func_declarator(AstNode *declarator, AstList *params,
                             bool is_variadic) {
    AstNode *n = alloc_node(AST_FUNC_DECL);
    n->data.func_decl.declarator = declarator;
    n->data.func_decl.params = params ? params : ast_list_new();
    n->data.func_decl.is_variadic = is_variadic;
    return n;
}

AstNode *ast_param(AstList *specs, AstNode *declarator) {
    AstNode *n = alloc_node(AST_PARAM);
    n->data.param.specs = specs ? specs : ast_list_new();
    n->data.param.declarator = declarator;
    return n;
}

AstNode *ast_ellipsis_param(void) {
    return alloc_node(AST_ELLIPSIS_PARAM);
}

/* ========== Type Constructors ========== */

AstNode *ast_type_spec(TypeSpecKind kind, const char *name, AstNode *spec) {
    AstNode *n = alloc_node(AST_TYPE_SPEC);
    n->data.type_spec.kind = kind;
    n->data.type_spec.name = dup_str(name);
    n->data.type_spec.spec = spec;
    return n;
}

AstNode *ast_struct_spec(const char *tag, AstList *members) {
    AstNode *n = alloc_node(AST_STRUCT_SPEC);
    n->data.struct_spec.tag = dup_str(tag);
    n->data.struct_spec.members = members;
    return n;
}

AstNode *ast_union_spec(const char *tag, AstList *members) {
    AstNode *n = alloc_node(AST_UNION_SPEC);
    n->data.struct_spec.tag = dup_str(tag);
    n->data.struct_spec.members = members;
    return n;
}

AstNode *ast_enum_spec(const char *tag, AstList *enumerators) {
    AstNode *n = alloc_node(AST_ENUM_SPEC);
    n->data.enum_spec.tag = dup_str(tag);
    n->data.enum_spec.enumerators = enumerators;
    return n;
}

AstNode *ast_enumerator(const char *name, AstNode *value) {
    AstNode *n = alloc_node(AST_ENUMERATOR);
    n->data.enumerator.name = dup_str(name);
    n->data.enumerator.value = value;
    return n;
}

AstNode *ast_type_name(AstList *specs, AstNode *abstract_decl) {
    AstNode *n = alloc_node(AST_TYPE_NAME);
    n->data.type_name.specs = specs ? specs : ast_list_new();
    n->data.type_name.abstract_decl = abstract_decl;
    return n;
}

AstNode *ast_struct_decl(AstList *specs, AstList *declarators) {
    AstNode *n = alloc_node(AST_STRUCT_DECL);
    n->data.struct_decl.specs = specs ? specs : ast_list_new();
    n->data.struct_decl.declarators =
        declarators ? declarators : ast_list_new();
    return n;
}

AstNode *ast_field_decl(AstNode *declarator, AstNode *bitfield) {
    AstNode *n = alloc_node(AST_FIELD_DECL);
    n->data.field_decl.declarator = declarator;
    n->data.field_decl.bitfield = bitfield;
    return n;
}

/* ========== Initializer Constructors ========== */

AstNode *ast_init_list(AstList *items) {
    AstNode *n = alloc_node(AST_INIT_LIST);
    n->data.init_list.items = items ? items : ast_list_new();
    return n;
}

AstNode *ast_designation(AstList *designators, AstNode *initializer) {
    AstNode *n = alloc_node(AST_DESIGNATION);
    n->data.designation.designators =
        designators ? designators : ast_list_new();
    n->data.designation.initializer = initializer;
    return n;
}

AstNode *ast_designator_field(const char *field) {
    AstNode *n = alloc_node(AST_DESIGNATOR);
    n->data.designator.is_field = true;
    n->data.designator.field = dup_str(field);
    n->data.designator.index = NULL;
    return n;
}

AstNode *ast_designator_index(AstNode *index) {
    AstNode *n = alloc_node(AST_DESIGNATOR);
    n->data.designator.is_field = false;
    n->data.designator.field = NULL;
    n->data.designator.index = index;
    return n;
}

/* ========== Statement Constructors ========== */

AstNode *ast_compound(AstList *items) {
    AstNode *n = alloc_node(AST_COMPOUND);
    n->data.compound.items = items ? items : ast_list_new();
    return n;
}

AstNode *ast_expr_stmt(AstNode *expr) {
    AstNode *n = alloc_node(AST_EXPR_STMT);
    n->data.expr_stmt.expr = expr;
    return n;
}

AstNode *ast_empty_stmt(void) {
    return alloc_node(AST_EMPTY_STMT);
}

AstNode *ast_if_stmt(AstNode *cond, AstNode *then_stmt, AstNode *else_stmt) {
    AstNode *n = alloc_node(AST_IF);
    n->data.if_stmt.cond = cond;
    n->data.if_stmt.then_stmt = then_stmt;
    n->data.if_stmt.else_stmt = else_stmt;
    return n;
}

AstNode *ast_switch_stmt(AstNode *expr, AstNode *body) {
    AstNode *n = alloc_node(AST_SWITCH);
    n->data.switch_stmt.expr = expr;
    n->data.switch_stmt.body = body;
    return n;
}

AstNode *ast_case_stmt(AstNode *expr, AstNode *stmt) {
    AstNode *n = alloc_node(AST_CASE);
    n->data.case_stmt.expr = expr;
    n->data.case_stmt.stmt = stmt;
    return n;
}

AstNode *ast_default_stmt(AstNode *stmt) {
    AstNode *n = alloc_node(AST_DEFAULT);
    n->data.default_stmt.stmt = stmt;
    return n;
}

AstNode *ast_while_stmt(AstNode *cond, AstNode *body) {
    AstNode *n = alloc_node(AST_WHILE);
    n->data.while_stmt.cond = cond;
    n->data.while_stmt.body = body;
    return n;
}

AstNode *ast_do_while_stmt(AstNode *body, AstNode *cond) {
    AstNode *n = alloc_node(AST_DO_WHILE);
    n->data.while_stmt.body = body;
    n->data.while_stmt.cond = cond;
    return n;
}

AstNode *ast_for_stmt(AstNode *init, AstNode *cond,
                      AstNode *incr, AstNode *body) {
    AstNode *n = alloc_node(AST_FOR);
    n->data.for_stmt.init = init;
    n->data.for_stmt.cond = cond;
    n->data.for_stmt.incr = incr;
    n->data.for_stmt.body = body;
    return n;
}

AstNode *ast_goto_stmt(const char *label) {
    AstNode *n = alloc_node(AST_GOTO);
    n->data.goto_stmt.label = dup_str(label);
    return n;
}

AstNode *ast_continue_stmt(void) {
    return alloc_node(AST_CONTINUE);
}

AstNode *ast_break_stmt(void) {
    return alloc_node(AST_BREAK);
}

AstNode *ast_return_stmt(AstNode *value) {
    AstNode *n = alloc_node(AST_RETURN);
    n->data.return_stmt.value = value;
    return n;
}

AstNode *ast_labeled_stmt(const char *label, AstNode *stmt) {
    AstNode *n = alloc_node(AST_LABELED);
    n->data.labeled_stmt.label = dup_str(label);
    n->data.labeled_stmt.stmt = stmt;
    return n;
}

/* ========== Top-level Constructors ========== */

AstNode *ast_translation_unit(AstList *decls) {
    AstNode *n = alloc_node(AST_TRANSLATION_UNIT);
    n->data.trans_unit.decls = decls ? decls : ast_list_new();
    return n;
}

AstNode *ast_func_def(AstList *specs, AstNode *declarator,
                      AstList *kr_decls, AstNode *body) {
    AstNode *n = alloc_node(AST_FUNC_DEF);
    n->data.func_def.specs = specs ? specs : ast_list_new();
    n->data.func_def.declarator = declarator;
    n->data.func_def.kr_decls = kr_decls;
    n->data.func_def.body = body;
    return n;
}

/* ========== Specifier Constructors ========== */

AstNode *ast_storage_class(StorageClass sc) {
    AstNode *n = alloc_node(AST_STORAGE_CLASS);
    n->data.storage_class.sc = sc;
    return n;
}

AstNode *ast_type_qual(int quals) {
    AstNode *n = alloc_node(AST_TYPE_QUAL);
    n->data.type_qual.quals = quals;
    return n;
}

AstNode *ast_func_spec(void) {
    return alloc_node(AST_FUNC_SPEC);
}

/* ========== Scoped Typedef Symbol Table (C99 6.7.7) ========== */

/*
 * Lexical feedback ("the lexer hack") distinguishes typedef-names from
 * ordinary identifiers. A stack of scoped bindings supports inner-block
 * shadowing of typedef names by variables or parameters.
 */
typedef struct SymEntry {
    char *name;
    bool is_typedef;
    int depth;
    struct SymEntry *next;
} SymEntry;

static SymEntry *symtab_head = NULL;
static int symtab_depth = 0;

void symtab_push_scope(void) {
    symtab_depth++;
}

void symtab_pop_scope(void) {
    while (symtab_head && symtab_head->depth == symtab_depth) {
        SymEntry *old = symtab_head;
        symtab_head = old->next;
        free(old->name);
        free(old);
    }
    if (symtab_depth > 0)
        symtab_depth--;
}

void symtab_add(const char *name, bool is_typedef) {
    if (!name)
        return;
    SymEntry *e = (SymEntry *)malloc(sizeof(SymEntry));
    if (!e) {
        fprintf(stderr, "Out of memory\n");
        exit(1);
    }
    e->name = dup_str(name);
    e->is_typedef = is_typedef;
    e->depth = symtab_depth;
    e->next = symtab_head;
    symtab_head = e;
}

bool symtab_is_typedef(const char *name) {
    if (!name)
        return false;
    for (SymEntry *e = symtab_head; e; e = e->next) {
        if (strcmp(e->name, name) == 0)
            return e->is_typedef;
    }
    return false;
}

void symtab_clear(void) {
    while (symtab_head) {
        SymEntry *old = symtab_head;
        symtab_head = old->next;
        free(old->name);
        free(old);
    }
    symtab_depth = 0;
}

const char *ast_declarator_name(const AstNode *decl) {
    while (decl) {
        switch (decl->kind) {
        case AST_NAME:
            return decl->data.name.id;
        case AST_POINTER:
            decl = decl->data.pointer.pointee;
            break;
        case AST_ARRAY_DECL:
            decl = decl->data.array_decl.declarator;
            break;
        case AST_FUNC_DECL:
            decl = decl->data.func_decl.declarator;
            break;
        case AST_INIT_DECLARATOR:
            decl = decl->data.init_decl.declarator;
            break;
        default:
            return NULL;
        }
    }
    return NULL;
}

bool ast_specs_has_typedef(const AstList *specs) {
    if (!specs)
        return false;
    for (int i = 0; i < specs->count; i++) {
        AstNode *s = specs->items[i];
        if (s && s->kind == AST_STORAGE_CLASS &&
            s->data.storage_class.sc == SC_TYPEDEF) {
            return true;
        }
    }
    return false;
}

/* ========== Memory Cleanup ========== */

void ast_free(AstNode *node) {
    if (!node)
        return;

    switch (node->kind) {
    case AST_INT:
    case AST_FLOAT:
    case AST_CHAR:
    case AST_ELLIPSIS_PARAM:
    case AST_CONTINUE:
    case AST_BREAK:
    case AST_EMPTY_STMT:
    case AST_STORAGE_CLASS:
    case AST_TYPE_QUAL:
    case AST_FUNC_SPEC:
        break;
    case AST_STRING:
        free(node->data.str_val);
        break;
    case AST_NAME:
    case AST_TYPEDEF_NAME:
        free(node->data.name.id);
        break;
    case AST_BINOP:
        ast_free(node->data.binop.left);
        ast_free(node->data.binop.right);
        break;
    case AST_UNARYOP:
        ast_free(node->data.unaryop.operand);
        break;
    case AST_ASSIGN:
        ast_free(node->data.assign.left);
        ast_free(node->data.assign.right);
        break;
    case AST_CALL:
        ast_free(node->data.call.func);
        ast_list_free(node->data.call.args);
        break;
    case AST_SUBSCRIPT:
        ast_free(node->data.subscript.array);
        ast_free(node->data.subscript.index);
        break;
    case AST_MEMBER:
    case AST_PTRMEMBER:
        ast_free(node->data.member.obj);
        free(node->data.member.member);
        break;
    case AST_TERNARY:
        ast_free(node->data.ternary.cond);
        ast_free(node->data.ternary.then_expr);
        ast_free(node->data.ternary.else_expr);
        break;
    case AST_COMMA:
        ast_free(node->data.comma.left);
        ast_free(node->data.comma.right);
        break;
    case AST_CAST:
    case AST_COMPOUND_LITERAL:
        ast_free(node->data.cast.type_name);
        ast_free(node->data.cast.expr);
        break;
    case AST_SIZEOF_EXPR:
    case AST_SIZEOF_TYPE:
        ast_free(node->data.sizeof_op.operand);
        break;
    case AST_DECL:
        ast_list_free(node->data.decl.specs);
        ast_list_free(node->data.decl.declarators);
        break;
    case AST_INIT_DECLARATOR:
        ast_free(node->data.init_decl.declarator);
        ast_free(node->data.init_decl.initializer);
        break;
    case AST_POINTER:
        ast_free(node->data.pointer.pointee);
        break;
    case AST_ARRAY_DECL:
        ast_free(node->data.array_decl.declarator);
        ast_free(node->data.array_decl.size);
        break;
    case AST_FUNC_DECL:
        ast_free(node->data.func_decl.declarator);
        ast_list_free(node->data.func_decl.params);
        break;
    case AST_PARAM:
        ast_list_free(node->data.param.specs);
        ast_free(node->data.param.declarator);
        break;
    case AST_TYPE_SPEC:
        free(node->data.type_spec.name);
        ast_free(node->data.type_spec.spec);
        break;
    case AST_STRUCT_SPEC:
    case AST_UNION_SPEC:
        free(node->data.struct_spec.tag);
        ast_list_free(node->data.struct_spec.members);
        break;
    case AST_ENUM_SPEC:
        free(node->data.enum_spec.tag);
        ast_list_free(node->data.enum_spec.enumerators);
        break;
    case AST_ENUMERATOR:
        free(node->data.enumerator.name);
        ast_free(node->data.enumerator.value);
        break;
    case AST_TYPE_NAME:
        ast_list_free(node->data.type_name.specs);
        ast_free(node->data.type_name.abstract_decl);
        break;
    case AST_STRUCT_DECL:
        ast_list_free(node->data.struct_decl.specs);
        ast_list_free(node->data.struct_decl.declarators);
        break;
    case AST_FIELD_DECL:
        ast_free(node->data.field_decl.declarator);
        ast_free(node->data.field_decl.bitfield);
        break;
    case AST_INIT_LIST:
        ast_list_free(node->data.init_list.items);
        break;
    case AST_DESIGNATION:
        ast_list_free(node->data.designation.designators);
        ast_free(node->data.designation.initializer);
        break;
    case AST_DESIGNATOR:
        free(node->data.designator.field);
        ast_free(node->data.designator.index);
        break;
    case AST_COMPOUND:
        ast_list_free(node->data.compound.items);
        break;
    case AST_EXPR_STMT:
        ast_free(node->data.expr_stmt.expr);
        break;
    case AST_IF:
        ast_free(node->data.if_stmt.cond);
        ast_free(node->data.if_stmt.then_stmt);
        ast_free(node->data.if_stmt.else_stmt);
        break;
    case AST_SWITCH:
        ast_free(node->data.switch_stmt.expr);
        ast_free(node->data.switch_stmt.body);
        break;
    case AST_CASE:
        ast_free(node->data.case_stmt.expr);
        ast_free(node->data.case_stmt.stmt);
        break;
    case AST_DEFAULT:
        ast_free(node->data.default_stmt.stmt);
        break;
    case AST_WHILE:
    case AST_DO_WHILE:
        ast_free(node->data.while_stmt.cond);
        ast_free(node->data.while_stmt.body);
        break;
    case AST_FOR:
        ast_free(node->data.for_stmt.init);
        ast_free(node->data.for_stmt.cond);
        ast_free(node->data.for_stmt.incr);
        ast_free(node->data.for_stmt.body);
        break;
    case AST_GOTO:
        free(node->data.goto_stmt.label);
        break;
    case AST_RETURN:
        ast_free(node->data.return_stmt.value);
        break;
    case AST_LABELED:
        free(node->data.labeled_stmt.label);
        ast_free(node->data.labeled_stmt.stmt);
        break;
    case AST_TRANSLATION_UNIT:
        ast_list_free(node->data.trans_unit.decls);
        break;
    case AST_FUNC_DEF:
        ast_list_free(node->data.func_def.specs);
        ast_free(node->data.func_def.declarator);
        ast_list_free(node->data.func_def.kr_decls);
        ast_free(node->data.func_def.body);
        break;
    }

    free(node);
}

/* ========== Name Tables ========== */

const char *ast_kind_name(AstKind kind) {
    switch (kind) {
    case AST_INT:              return "INT";
    case AST_FLOAT:            return "FLOAT";
    case AST_CHAR:             return "CHAR";
    case AST_STRING:           return "STRING";
    case AST_NAME:             return "NAME";
    case AST_BINOP:            return "BINOP";
    case AST_UNARYOP:          return "UNARYOP";
    case AST_ASSIGN:           return "ASSIGN";
    case AST_CALL:             return "CALL";
    case AST_SUBSCRIPT:        return "SUBSCRIPT";
    case AST_MEMBER:           return "MEMBER";
    case AST_PTRMEMBER:        return "PTRMEMBER";
    case AST_TERNARY:          return "TERNARY";
    case AST_COMMA:            return "COMMA";
    case AST_CAST:             return "CAST";
    case AST_COMPOUND_LITERAL: return "COMPOUND_LITERAL";
    case AST_SIZEOF_EXPR:      return "SIZEOF_EXPR";
    case AST_SIZEOF_TYPE:      return "SIZEOF_TYPE";
    case AST_DECL:             return "DECL";
    case AST_INIT_DECLARATOR:  return "INIT_DECLARATOR";
    case AST_POINTER:          return "POINTER";
    case AST_ARRAY_DECL:       return "ARRAY_DECL";
    case AST_FUNC_DECL:        return "FUNC_DECL";
    case AST_PARAM:            return "PARAM";
    case AST_ELLIPSIS_PARAM:   return "ELLIPSIS_PARAM";
    case AST_TYPE_SPEC:        return "TYPE_SPEC";
    case AST_STRUCT_SPEC:      return "STRUCT_SPEC";
    case AST_UNION_SPEC:       return "UNION_SPEC";
    case AST_ENUM_SPEC:        return "ENUM_SPEC";
    case AST_ENUMERATOR:       return "ENUMERATOR";
    case AST_TYPEDEF_NAME:     return "TYPEDEF_NAME";
    case AST_TYPE_NAME:        return "TYPE_NAME";
    case AST_STRUCT_DECL:      return "STRUCT_DECL";
    case AST_FIELD_DECL:       return "FIELD_DECL";
    case AST_INIT_LIST:        return "INIT_LIST";
    case AST_DESIGNATION:      return "DESIGNATION";
    case AST_DESIGNATOR:       return "DESIGNATOR";
    case AST_COMPOUND:         return "COMPOUND";
    case AST_EXPR_STMT:        return "EXPR_STMT";
    case AST_IF:               return "IF";
    case AST_SWITCH:           return "SWITCH";
    case AST_CASE:             return "CASE";
    case AST_DEFAULT:          return "DEFAULT";
    case AST_WHILE:            return "WHILE";
    case AST_DO_WHILE:         return "DO_WHILE";
    case AST_FOR:              return "FOR";
    case AST_GOTO:             return "GOTO";
    case AST_CONTINUE:         return "CONTINUE";
    case AST_BREAK:            return "BREAK";
    case AST_RETURN:           return "RETURN";
    case AST_LABELED:          return "LABELED";
    case AST_EMPTY_STMT:       return "EMPTY_STMT";
    case AST_TRANSLATION_UNIT: return "TRANSLATION_UNIT";
    case AST_FUNC_DEF:         return "FUNC_DEF";
    case AST_STORAGE_CLASS:    return "STORAGE_CLASS";
    case AST_TYPE_QUAL:        return "TYPE_QUAL";
    case AST_FUNC_SPEC:        return "FUNC_SPEC";
    }
    return "UNKNOWN";
}

const char *op_name(Operator op) {
    switch (op) {
    case OP_ADD:           return "+";
    case OP_SUB:           return "-";
    case OP_MUL:           return "*";
    case OP_DIV:           return "/";
    case OP_MOD:           return "%";
    case OP_LSHIFT:        return "<<";
    case OP_RSHIFT:        return ">>";
    case OP_BITOR:         return "|";
    case OP_BITXOR:        return "^";
    case OP_BITAND:        return "&";
    case OP_AND:           return "&&";
    case OP_OR:            return "||";
    case OP_EQ:            return "==";
    case OP_NE:            return "!=";
    case OP_LT:            return "<";
    case OP_LE:            return "<=";
    case OP_GT:            return ">";
    case OP_GE:            return ">=";
    case OP_NOT:           return "!";
    case OP_BITNOT:        return "~";
    case OP_NEG:           return "-";
    case OP_POS:           return "+";
    case OP_DEREF:         return "*";
    case OP_ADDROF:        return "&";
    case OP_PREINC:        return "++(pre)";
    case OP_PREDEC:        return "--(pre)";
    case OP_POSTINC:       return "++(post)";
    case OP_POSTDEC:       return "--(post)";
    case OP_ASSIGN:        return "=";
    case OP_ADD_ASSIGN:    return "+=";
    case OP_SUB_ASSIGN:    return "-=";
    case OP_MUL_ASSIGN:    return "*=";
    case OP_DIV_ASSIGN:    return "/=";
    case OP_MOD_ASSIGN:    return "%=";
    case OP_LSHIFT_ASSIGN: return "<<=";
    case OP_RSHIFT_ASSIGN: return ">>=";
    case OP_AND_ASSIGN:    return "&=";
    case OP_XOR_ASSIGN:    return "^=";
    case OP_OR_ASSIGN:     return "|=";
    }
    return "?";
}

static const char *storage_class_name(StorageClass sc) {
    switch (sc) {
    case SC_NONE:     return "";
    case SC_TYPEDEF:  return "typedef";
    case SC_EXTERN:   return "extern";
    case SC_STATIC:   return "static";
    case SC_AUTO:     return "auto";
    case SC_REGISTER: return "register";
    }
    return "?";
}

static const char *type_spec_kind_name(TypeSpecKind k) {
    switch (k) {
    case TS_VOID:         return "void";
    case TS_CHAR:         return "char";
    case TS_SHORT:        return "short";
    case TS_INT:          return "int";
    case TS_LONG:         return "long";
    case TS_FLOAT:        return "float";
    case TS_DOUBLE:       return "double";
    case TS_SIGNED:       return "signed";
    case TS_UNSIGNED:     return "unsigned";
    case TS_BOOL:         return "_Bool";
    case TS_COMPLEX:      return "_Complex";
    case TS_IMAGINARY:    return "_Imaginary";
    case TS_STRUCT:       return "struct";
    case TS_UNION:        return "union";
    case TS_ENUM:         return "enum";
    case TS_TYPEDEF_NAME: return "typedef-name";
    }
    return "?";
}

/* ========== ASCII Tree Printer ========== */

static void print_indent(int indent) {
    for (int i = 0; i < indent; i++)
        printf("  ");
}

static void print_escaped_char(int ch) {
    switch (ch) {
    case '\a': printf("\\a"); break;
    case '\b': printf("\\b"); break;
    case '\f': printf("\\f"); break;
    case '\n': printf("\\n"); break;
    case '\r': printf("\\r"); break;
    case '\t': printf("\\t"); break;
    case '\v': printf("\\v"); break;
    case '\\': printf("\\\\"); break;
    case '\'': printf("\\'"); break;
    case '\0': printf("\\0"); break;
    default:
        if (ch >= 0x20 && ch <= 0x7e)
            putchar(ch);
        else
            printf("\\x%02x", ch & 0xff);
        break;
    }
}

static void print_escaped_str(const char *s) {
    if (!s)
        return;
    for (; *s; s++) {
        unsigned char c = (unsigned char)*s;
        switch (c) {
        case '\n': printf("\\n"); break;
        case '\r': printf("\\r"); break;
        case '\t': printf("\\t"); break;
        case '\\': printf("\\\\"); break;
        case '"':  printf("\\\""); break;
        default:
            if (c >= 0x20 && c <= 0x7e)
                putchar(c);
            else
                printf("\\x%02x", c);
            break;
        }
    }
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
    case AST_CHAR:
        printf(": '");
        print_escaped_char(node->data.char_val);
        printf("' (%d)\n", node->data.char_val);
        break;
    case AST_STRING:
        printf(": \"");
        print_escaped_str(node->data.str_val);
        printf("\"\n");
        break;
    case AST_NAME:
    case AST_TYPEDEF_NAME:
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
    case AST_ASSIGN:
        printf(": %s\n", op_name(node->data.assign.op));
        print_indent(indent + 1); printf("lhs:\n");
        ast_print(node->data.assign.left, indent + 2);
        print_indent(indent + 1); printf("rhs:\n");
        ast_print(node->data.assign.right, indent + 2);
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
        print_indent(indent + 1); printf("array:\n");
        ast_print(node->data.subscript.array, indent + 2);
        print_indent(indent + 1); printf("index:\n");
        ast_print(node->data.subscript.index, indent + 2);
        break;
    case AST_MEMBER:
    case AST_PTRMEMBER:
        printf(": %s%s\n", node->kind == AST_PTRMEMBER ? "->" : ".",
               node->data.member.member ? node->data.member.member : "");
        ast_print(node->data.member.obj, indent + 1);
        break;
    case AST_TERNARY:
        printf("\n");
        print_indent(indent + 1); printf("cond:\n");
        ast_print(node->data.ternary.cond, indent + 2);
        print_indent(indent + 1); printf("then:\n");
        ast_print(node->data.ternary.then_expr, indent + 2);
        print_indent(indent + 1); printf("else:\n");
        ast_print(node->data.ternary.else_expr, indent + 2);
        break;
    case AST_COMMA:
        printf("\n");
        ast_print(node->data.comma.left, indent + 1);
        ast_print(node->data.comma.right, indent + 1);
        break;
    case AST_CAST:
    case AST_COMPOUND_LITERAL:
        printf("\n");
        print_indent(indent + 1); printf("type:\n");
        ast_print(node->data.cast.type_name, indent + 2);
        print_indent(indent + 1);
        printf("%s:\n", node->kind == AST_CAST ? "expr" : "init");
        ast_print(node->data.cast.expr, indent + 2);
        break;
    case AST_SIZEOF_EXPR:
    case AST_SIZEOF_TYPE:
        printf("\n");
        ast_print(node->data.sizeof_op.operand, indent + 1);
        break;
    case AST_DECL:
        printf("\n");
        if (node->data.decl.specs && node->data.decl.specs->count > 0) {
            print_indent(indent + 1); printf("specs:\n");
            print_list(node->data.decl.specs, indent + 2);
        }
        if (node->data.decl.declarators &&
            node->data.decl.declarators->count > 0) {
            print_indent(indent + 1); printf("declarators:\n");
            print_list(node->data.decl.declarators, indent + 2);
        }
        break;
    case AST_INIT_DECLARATOR:
        printf("\n");
        print_indent(indent + 1); printf("declarator:\n");
        ast_print(node->data.init_decl.declarator, indent + 2);
        if (node->data.init_decl.initializer) {
            print_indent(indent + 1); printf("init:\n");
            ast_print(node->data.init_decl.initializer, indent + 2);
        }
        break;
    case AST_POINTER:
        printf("\n");
        if (node->data.pointer.qualifiers) {
            print_indent(indent + 1);
            printf("qualifiers:");
            if (node->data.pointer.qualifiers & TQ_CONST)
                printf(" const");
            if (node->data.pointer.qualifiers & TQ_VOLATILE)
                printf(" volatile");
            if (node->data.pointer.qualifiers & TQ_RESTRICT)
                printf(" restrict");
            printf("\n");
        }
        if (node->data.pointer.pointee)
            ast_print(node->data.pointer.pointee, indent + 1);
        break;
    case AST_ARRAY_DECL:
        printf("%s%s",
               node->data.array_decl.has_static ? " static" : "",
               node->data.array_decl.is_vla_star ? " [*]" : "");
        if (node->data.array_decl.qualifiers & TQ_CONST) printf(" const");
        if (node->data.array_decl.qualifiers & TQ_VOLATILE) printf(" volatile");
        if (node->data.array_decl.qualifiers & TQ_RESTRICT) printf(" restrict");
        printf("\n");
        ast_print(node->data.array_decl.declarator, indent + 1);
        if (node->data.array_decl.size) {
            print_indent(indent + 1); printf("size:\n");
            ast_print(node->data.array_decl.size, indent + 2);
        }
        break;
    case AST_FUNC_DECL:
        printf("%s\n",
               node->data.func_decl.is_variadic ? " (variadic)" : "");
        ast_print(node->data.func_decl.declarator, indent + 1);
        if (node->data.func_decl.params &&
            node->data.func_decl.params->count > 0) {
            print_indent(indent + 1); printf("params:\n");
            print_list(node->data.func_decl.params, indent + 2);
        }
        break;
    case AST_PARAM:
        printf("\n");
        if (node->data.param.specs && node->data.param.specs->count > 0) {
            print_indent(indent + 1); printf("specs:\n");
            print_list(node->data.param.specs, indent + 2);
        }
        if (node->data.param.declarator) {
            print_indent(indent + 1); printf("declarator:\n");
            ast_print(node->data.param.declarator, indent + 2);
        }
        break;
    case AST_TYPE_SPEC:
        printf(": %s", type_spec_kind_name(node->data.type_spec.kind));
        if (node->data.type_spec.name)
            printf(" %s", node->data.type_spec.name);
        printf("\n");
        if (node->data.type_spec.spec)
            ast_print(node->data.type_spec.spec, indent + 1);
        break;
    case AST_STRUCT_SPEC:
    case AST_UNION_SPEC:
        if (node->data.struct_spec.tag)
            printf(": %s\n", node->data.struct_spec.tag);
        else
            printf("\n");
        if (node->data.struct_spec.members) {
            print_indent(indent + 1); printf("members:\n");
            print_list(node->data.struct_spec.members, indent + 2);
        }
        break;
    case AST_ENUM_SPEC:
        if (node->data.enum_spec.tag)
            printf(": %s\n", node->data.enum_spec.tag);
        else
            printf("\n");
        if (node->data.enum_spec.enumerators) {
            print_indent(indent + 1); printf("enumerators:\n");
            print_list(node->data.enum_spec.enumerators, indent + 2);
        }
        break;
    case AST_ENUMERATOR:
        printf(": %s",
               node->data.enumerator.name ? node->data.enumerator.name : "");
        if (node->data.enumerator.value) {
            printf("\n");
            print_indent(indent + 1); printf("value:\n");
            ast_print(node->data.enumerator.value, indent + 2);
        } else {
            printf("\n");
        }
        break;
    case AST_TYPE_NAME:
        printf("\n");
        if (node->data.type_name.specs &&
            node->data.type_name.specs->count > 0) {
            print_list(node->data.type_name.specs, indent + 1);
        }
        if (node->data.type_name.abstract_decl)
            ast_print(node->data.type_name.abstract_decl, indent + 1);
        break;
    case AST_STRUCT_DECL:
        printf("\n");
        if (node->data.struct_decl.specs &&
            node->data.struct_decl.specs->count > 0) {
            print_indent(indent + 1); printf("specs:\n");
            print_list(node->data.struct_decl.specs, indent + 2);
        }
        if (node->data.struct_decl.declarators &&
            node->data.struct_decl.declarators->count > 0) {
            print_indent(indent + 1); printf("declarators:\n");
            print_list(node->data.struct_decl.declarators, indent + 2);
        }
        break;
    case AST_FIELD_DECL:
        printf("\n");
        if (node->data.field_decl.declarator)
            ast_print(node->data.field_decl.declarator, indent + 1);
        if (node->data.field_decl.bitfield) {
            print_indent(indent + 1); printf("bits:\n");
            ast_print(node->data.field_decl.bitfield, indent + 2);
        }
        break;
    case AST_INIT_LIST:
        printf("\n");
        print_list(node->data.init_list.items, indent + 1);
        break;
    case AST_DESIGNATION:
        printf("\n");
        if (node->data.designation.designators &&
            node->data.designation.designators->count > 0) {
            print_indent(indent + 1); printf("designators:\n");
            print_list(node->data.designation.designators, indent + 2);
        }
        print_indent(indent + 1); printf("init:\n");
        ast_print(node->data.designation.initializer, indent + 2);
        break;
    case AST_DESIGNATOR:
        if (node->data.designator.is_field) {
            printf(": .%s\n",
                   node->data.designator.field ?
                   node->data.designator.field : "");
        } else {
            printf(": []\n");
            ast_print(node->data.designator.index, indent + 1);
        }
        break;
    case AST_COMPOUND:
        printf("\n");
        print_list(node->data.compound.items, indent + 1);
        break;
    case AST_EXPR_STMT:
        printf("\n");
        if (node->data.expr_stmt.expr)
            ast_print(node->data.expr_stmt.expr, indent + 1);
        break;
    case AST_IF:
        printf("\n");
        print_indent(indent + 1); printf("cond:\n");
        ast_print(node->data.if_stmt.cond, indent + 2);
        print_indent(indent + 1); printf("then:\n");
        ast_print(node->data.if_stmt.then_stmt, indent + 2);
        if (node->data.if_stmt.else_stmt) {
            print_indent(indent + 1); printf("else:\n");
            ast_print(node->data.if_stmt.else_stmt, indent + 2);
        }
        break;
    case AST_SWITCH:
        printf("\n");
        print_indent(indent + 1); printf("expr:\n");
        ast_print(node->data.switch_stmt.expr, indent + 2);
        print_indent(indent + 1); printf("body:\n");
        ast_print(node->data.switch_stmt.body, indent + 2);
        break;
    case AST_CASE:
        printf("\n");
        print_indent(indent + 1); printf("value:\n");
        ast_print(node->data.case_stmt.expr, indent + 2);
        print_indent(indent + 1); printf("stmt:\n");
        ast_print(node->data.case_stmt.stmt, indent + 2);
        break;
    case AST_DEFAULT:
        printf("\n");
        ast_print(node->data.default_stmt.stmt, indent + 1);
        break;
    case AST_WHILE:
        printf("\n");
        print_indent(indent + 1); printf("cond:\n");
        ast_print(node->data.while_stmt.cond, indent + 2);
        print_indent(indent + 1); printf("body:\n");
        ast_print(node->data.while_stmt.body, indent + 2);
        break;
    case AST_DO_WHILE:
        printf("\n");
        print_indent(indent + 1); printf("body:\n");
        ast_print(node->data.while_stmt.body, indent + 2);
        print_indent(indent + 1); printf("cond:\n");
        ast_print(node->data.while_stmt.cond, indent + 2);
        break;
    case AST_FOR:
        printf("\n");
        if (node->data.for_stmt.init) {
            print_indent(indent + 1); printf("init:\n");
            ast_print(node->data.for_stmt.init, indent + 2);
        }
        if (node->data.for_stmt.cond) {
            print_indent(indent + 1); printf("cond:\n");
            ast_print(node->data.for_stmt.cond, indent + 2);
        }
        if (node->data.for_stmt.incr) {
            print_indent(indent + 1); printf("incr:\n");
            ast_print(node->data.for_stmt.incr, indent + 2);
        }
        print_indent(indent + 1); printf("body:\n");
        ast_print(node->data.for_stmt.body, indent + 2);
        break;
    case AST_GOTO:
        printf(": %s\n",
               node->data.goto_stmt.label ? node->data.goto_stmt.label : "");
        break;
    case AST_RETURN:
        printf("\n");
        if (node->data.return_stmt.value)
            ast_print(node->data.return_stmt.value, indent + 1);
        break;
    case AST_LABELED:
        printf(": %s\n",
               node->data.labeled_stmt.label ?
               node->data.labeled_stmt.label : "");
        ast_print(node->data.labeled_stmt.stmt, indent + 1);
        break;
    case AST_TRANSLATION_UNIT:
        printf("\n");
        print_list(node->data.trans_unit.decls, indent + 1);
        break;
    case AST_FUNC_DEF:
        printf("\n");
        if (node->data.func_def.specs && node->data.func_def.specs->count > 0) {
            print_indent(indent + 1); printf("specs:\n");
            print_list(node->data.func_def.specs, indent + 2);
        }
        print_indent(indent + 1); printf("declarator:\n");
        ast_print(node->data.func_def.declarator, indent + 2);
        if (node->data.func_def.kr_decls &&
            node->data.func_def.kr_decls->count > 0) {
            print_indent(indent + 1); printf("kr_decls:\n");
            print_list(node->data.func_def.kr_decls, indent + 2);
        }
        print_indent(indent + 1); printf("body:\n");
        ast_print(node->data.func_def.body, indent + 2);
        break;
    case AST_STORAGE_CLASS:
        printf(": %s\n", storage_class_name(node->data.storage_class.sc));
        break;
    case AST_TYPE_QUAL:
        printf(":");
        if (node->data.type_qual.quals & TQ_CONST) printf(" const");
        if (node->data.type_qual.quals & TQ_VOLATILE) printf(" volatile");
        if (node->data.type_qual.quals & TQ_RESTRICT) printf(" restrict");
        printf("\n");
        break;
    case AST_CONTINUE:
    case AST_BREAK:
    case AST_EMPTY_STMT:
    case AST_ELLIPSIS_PARAM:
    case AST_FUNC_SPEC:
        printf("\n");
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

static int dot_emit_node(AstNode *node, FILE *out, int *next_id);

static void dot_edge(FILE *out, int parent, AstNode *child,
                     const char *label, int *next_id) {
    if (!child)
        return;
    int cid = dot_emit_node(child, out, next_id);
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

static int dot_emit_node(AstNode *node, FILE *out, int *next_id) {
    int id = (*next_id)++;
    fprintf(out, "  n%d [label=\"%s", id, ast_kind_name(node->kind));

    switch (node->kind) {
    case AST_INT:
        fprintf(out, ": %llu", node->data.int_val);
        break;
    case AST_FLOAT:
        fprintf(out, ": %g", node->data.float_val);
        break;
    case AST_CHAR:
        fprintf(out, ": %d", node->data.char_val);
        break;
    case AST_STRING:
        fputs(": ", out);
        dot_escape(out, node->data.str_val);
        break;
    case AST_NAME:
    case AST_TYPEDEF_NAME:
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
    case AST_ASSIGN:
        fputs(": ", out);
        dot_escape(out, op_name(node->data.assign.op));
        break;
    case AST_MEMBER:
    case AST_PTRMEMBER:
        fputs(node->kind == AST_PTRMEMBER ? ": ->" : ": .", out);
        dot_escape(out, node->data.member.member);
        break;
    case AST_TYPE_SPEC:
        fprintf(out, ": %s", type_spec_kind_name(node->data.type_spec.kind));
        if (node->data.type_spec.name) {
            fputc(' ', out);
            dot_escape(out, node->data.type_spec.name);
        }
        break;
    case AST_STORAGE_CLASS:
        fprintf(out, ": %s", storage_class_name(node->data.storage_class.sc));
        break;
    case AST_GOTO:
        fputs(": ", out);
        dot_escape(out, node->data.goto_stmt.label);
        break;
    case AST_LABELED:
        fputs(": ", out);
        dot_escape(out, node->data.labeled_stmt.label);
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
    case AST_ASSIGN:
        dot_edge(out, id, node->data.assign.left, "lhs", next_id);
        dot_edge(out, id, node->data.assign.right, "rhs", next_id);
        break;
    case AST_CALL:
        dot_edge(out, id, node->data.call.func, "func", next_id);
        dot_edge_list(out, id, node->data.call.args, "arg", next_id);
        break;
    case AST_SUBSCRIPT:
        dot_edge(out, id, node->data.subscript.array, "arr", next_id);
        dot_edge(out, id, node->data.subscript.index, "idx", next_id);
        break;
    case AST_MEMBER:
    case AST_PTRMEMBER:
        dot_edge(out, id, node->data.member.obj, NULL, next_id);
        break;
    case AST_TERNARY:
        dot_edge(out, id, node->data.ternary.cond, "cond", next_id);
        dot_edge(out, id, node->data.ternary.then_expr, "then", next_id);
        dot_edge(out, id, node->data.ternary.else_expr, "else", next_id);
        break;
    case AST_COMMA:
        dot_edge(out, id, node->data.comma.left, NULL, next_id);
        dot_edge(out, id, node->data.comma.right, NULL, next_id);
        break;
    case AST_CAST:
    case AST_COMPOUND_LITERAL:
        dot_edge(out, id, node->data.cast.type_name, "type", next_id);
        dot_edge(out, id, node->data.cast.expr, "val", next_id);
        break;
    case AST_SIZEOF_EXPR:
    case AST_SIZEOF_TYPE:
        dot_edge(out, id, node->data.sizeof_op.operand, NULL, next_id);
        break;
    case AST_DECL:
        dot_edge_list(out, id, node->data.decl.specs, "spec", next_id);
        dot_edge_list(out, id, node->data.decl.declarators, "decl", next_id);
        break;
    case AST_INIT_DECLARATOR:
        dot_edge(out, id, node->data.init_decl.declarator, "decl", next_id);
        dot_edge(out, id, node->data.init_decl.initializer, "init", next_id);
        break;
    case AST_POINTER:
        dot_edge(out, id, node->data.pointer.pointee, NULL, next_id);
        break;
    case AST_ARRAY_DECL:
        dot_edge(out, id, node->data.array_decl.declarator, NULL, next_id);
        dot_edge(out, id, node->data.array_decl.size, "size", next_id);
        break;
    case AST_FUNC_DECL:
        dot_edge(out, id, node->data.func_decl.declarator, NULL, next_id);
        dot_edge_list(out, id, node->data.func_decl.params, "param", next_id);
        break;
    case AST_PARAM:
        dot_edge_list(out, id, node->data.param.specs, "spec", next_id);
        dot_edge(out, id, node->data.param.declarator, "decl", next_id);
        break;
    case AST_TYPE_SPEC:
        dot_edge(out, id, node->data.type_spec.spec, NULL, next_id);
        break;
    case AST_STRUCT_SPEC:
    case AST_UNION_SPEC:
        dot_edge_list(out, id, node->data.struct_spec.members, "mem", next_id);
        break;
    case AST_ENUM_SPEC:
        dot_edge_list(out, id, node->data.enum_spec.enumerators,
                      "enum", next_id);
        break;
    case AST_ENUMERATOR:
        dot_edge(out, id, node->data.enumerator.value, "val", next_id);
        break;
    case AST_TYPE_NAME:
        dot_edge_list(out, id, node->data.type_name.specs, "spec", next_id);
        dot_edge(out, id, node->data.type_name.abstract_decl, "decl", next_id);
        break;
    case AST_STRUCT_DECL:
        dot_edge_list(out, id, node->data.struct_decl.specs, "spec", next_id);
        dot_edge_list(out, id, node->data.struct_decl.declarators,
                      "field", next_id);
        break;
    case AST_FIELD_DECL:
        dot_edge(out, id, node->data.field_decl.declarator, NULL, next_id);
        dot_edge(out, id, node->data.field_decl.bitfield, "bits", next_id);
        break;
    case AST_INIT_LIST:
        dot_edge_list(out, id, node->data.init_list.items, NULL, next_id);
        break;
    case AST_DESIGNATION:
        dot_edge_list(out, id, node->data.designation.designators,
                      "desig", next_id);
        dot_edge(out, id, node->data.designation.initializer, "init", next_id);
        break;
    case AST_DESIGNATOR:
        dot_edge(out, id, node->data.designator.index, "idx", next_id);
        break;
    case AST_COMPOUND:
        dot_edge_list(out, id, node->data.compound.items, NULL, next_id);
        break;
    case AST_EXPR_STMT:
        dot_edge(out, id, node->data.expr_stmt.expr, NULL, next_id);
        break;
    case AST_IF:
        dot_edge(out, id, node->data.if_stmt.cond, "cond", next_id);
        dot_edge(out, id, node->data.if_stmt.then_stmt, "then", next_id);
        dot_edge(out, id, node->data.if_stmt.else_stmt, "else", next_id);
        break;
    case AST_SWITCH:
        dot_edge(out, id, node->data.switch_stmt.expr, "expr", next_id);
        dot_edge(out, id, node->data.switch_stmt.body, "body", next_id);
        break;
    case AST_CASE:
        dot_edge(out, id, node->data.case_stmt.expr, "val", next_id);
        dot_edge(out, id, node->data.case_stmt.stmt, "stmt", next_id);
        break;
    case AST_DEFAULT:
        dot_edge(out, id, node->data.default_stmt.stmt, NULL, next_id);
        break;
    case AST_WHILE:
    case AST_DO_WHILE:
        dot_edge(out, id, node->data.while_stmt.cond, "cond", next_id);
        dot_edge(out, id, node->data.while_stmt.body, "body", next_id);
        break;
    case AST_FOR:
        dot_edge(out, id, node->data.for_stmt.init, "init", next_id);
        dot_edge(out, id, node->data.for_stmt.cond, "cond", next_id);
        dot_edge(out, id, node->data.for_stmt.incr, "incr", next_id);
        dot_edge(out, id, node->data.for_stmt.body, "body", next_id);
        break;
    case AST_RETURN:
        dot_edge(out, id, node->data.return_stmt.value, NULL, next_id);
        break;
    case AST_LABELED:
        dot_edge(out, id, node->data.labeled_stmt.stmt, NULL, next_id);
        break;
    case AST_TRANSLATION_UNIT:
        dot_edge_list(out, id, node->data.trans_unit.decls, NULL, next_id);
        break;
    case AST_FUNC_DEF:
        dot_edge_list(out, id, node->data.func_def.specs, "spec", next_id);
        dot_edge(out, id, node->data.func_def.declarator, "decl", next_id);
        dot_edge_list(out, id, node->data.func_def.kr_decls, "kr", next_id);
        dot_edge(out, id, node->data.func_def.body, "body", next_id);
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
        dot_emit_node(node, out, &next_id);
    fputs("}\n", out);
}
