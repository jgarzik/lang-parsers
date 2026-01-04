/*
 * ast.c - C99 AST Implementation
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
    n->lineno = yylineno;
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

/* ========== Literal Constructors ========== */

AstNode *ast_int(long long value) {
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

AstNode *ast_array_decl(AstNode *declarator, AstNode *size, bool has_static, int qualifiers, bool is_vla_star) {
    AstNode *n = alloc_node(AST_ARRAY_DECL);
    n->data.array_decl.declarator = declarator;
    n->data.array_decl.size = size;
    n->data.array_decl.has_static = has_static;
    n->data.array_decl.qualifiers = qualifiers;
    n->data.array_decl.is_vla_star = is_vla_star;
    return n;
}

AstNode *ast_func_declarator(AstNode *declarator, AstList *params, bool is_variadic) {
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

AstNode *ast_param_list(AstList *params, bool is_variadic) {
    AstNode *n = alloc_node(AST_PARAM_LIST);
    n->data.param_list.params = params ? params : ast_list_new();
    n->data.param_list.is_variadic = is_variadic;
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
    n->data.struct_decl.declarators = declarators ? declarators : ast_list_new();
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
    n->data.designation.designators = designators ? designators : ast_list_new();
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

AstNode *ast_for_stmt(AstNode *init, AstNode *cond, AstNode *incr, AstNode *body) {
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

AstNode *ast_func_def(AstList *specs, AstNode *declarator, AstNode *body) {
    AstNode *n = alloc_node(AST_FUNC_DEF);
    n->data.func_def.specs = specs ? specs : ast_list_new();
    n->data.func_def.declarator = declarator;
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

/* ========== Debug ========== */

const char *ast_kind_name(AstKind kind) {
    static const char *names[] = {
        "INT", "FLOAT", "CHAR", "STRING",
        "NAME", "BINOP", "UNARYOP", "ASSIGN", "CALL",
        "SUBSCRIPT", "MEMBER", "PTRMEMBER", "TERNARY", "COMMA",
        "CAST", "SIZEOF_EXPR", "SIZEOF_TYPE",
        "DECL", "INIT_DECLARATOR", "POINTER", "ARRAY_DECL",
        "FUNC_DECL", "PARAM", "PARAM_LIST", "ELLIPSIS_PARAM",
        "TYPE_SPEC", "STRUCT_SPEC", "UNION_SPEC", "ENUM_SPEC",
        "ENUMERATOR", "TYPEDEF_NAME", "TYPE_NAME",
        "STRUCT_DECL", "FIELD_DECL",
        "INIT_LIST", "DESIGNATION", "DESIGNATOR",
        "COMPOUND", "EXPR_STMT", "IF", "SWITCH",
        "CASE", "DEFAULT", "WHILE", "DO_WHILE", "FOR",
        "GOTO", "CONTINUE", "BREAK", "RETURN", "LABELED",
        "EMPTY_STMT",
        "TRANSLATION_UNIT", "FUNC_DEF",
        "STORAGE_CLASS", "TYPE_QUAL", "FUNC_SPEC"
    };
    if (kind >= 0 && kind < (int)(sizeof(names)/sizeof(names[0])))
        return names[kind];
    return "UNKNOWN";
}

const char *op_name(Operator op) {
    static const char *names[] = {
        "+", "-", "*", "/", "%",
        "<<", ">>", "|", "^", "&",
        "&&", "||",
        "==", "!=", "<", "<=", ">", ">=",
        "!", "~", "-", "+", "*", "&",
        "++", "--", "++", "--",
        "=", "+=", "-=", "*=",
        "/=", "%=", "<<=", ">>=",
        "&=", "^=", "|="
    };
    if (op >= 0 && op < (int)(sizeof(names)/sizeof(names[0])))
        return names[op];
    return "?";
}

static const char *storage_class_name(StorageClass sc) {
    switch (sc) {
    case SC_NONE: return "";
    case SC_TYPEDEF: return "typedef";
    case SC_EXTERN: return "extern";
    case SC_STATIC: return "static";
    case SC_AUTO: return "auto";
    case SC_REGISTER: return "register";
    }
    return "?";
}

static const char *type_spec_kind_name(TypeSpecKind k) {
    switch (k) {
    case TS_VOID: return "void";
    case TS_CHAR: return "char";
    case TS_SHORT: return "short";
    case TS_INT: return "int";
    case TS_LONG: return "long";
    case TS_FLOAT: return "float";
    case TS_DOUBLE: return "double";
    case TS_SIGNED: return "signed";
    case TS_UNSIGNED: return "unsigned";
    case TS_BOOL: return "_Bool";
    case TS_COMPLEX: return "_Complex";
    case TS_IMAGINARY: return "_Imaginary";
    case TS_STRUCT: return "struct";
    case TS_UNION: return "union";
    case TS_ENUM: return "enum";
    case TS_TYPEDEF_NAME: return "typedef-name";
    }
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
    case AST_INT:
        printf(": %lld\n", node->data.int_val);
        break;
    case AST_FLOAT:
        printf(": %g\n", node->data.float_val);
        break;
    case AST_CHAR:
        printf(": '%c' (%d)\n", node->data.char_val, node->data.char_val);
        break;
    case AST_STRING:
        printf(": \"%s\"\n", node->data.str_val ? node->data.str_val : "");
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
        printf("\n");
        print_indent(indent + 1); printf("type:\n");
        ast_print(node->data.cast.type_name, indent + 2);
        print_indent(indent + 1); printf("expr:\n");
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
        if (node->data.decl.declarators && node->data.decl.declarators->count > 0) {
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
            if (node->data.pointer.qualifiers & TQ_CONST) printf(" const");
            if (node->data.pointer.qualifiers & TQ_VOLATILE) printf(" volatile");
            if (node->data.pointer.qualifiers & TQ_RESTRICT) printf(" restrict");
            printf("\n");
        }
        if (node->data.pointer.pointee) {
            ast_print(node->data.pointer.pointee, indent + 1);
        }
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
        printf("%s\n", node->data.func_decl.is_variadic ? " (variadic)" : "");
        ast_print(node->data.func_decl.declarator, indent + 1);
        if (node->data.func_decl.params && node->data.func_decl.params->count > 0) {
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
        if (node->data.type_spec.name) {
            printf(" %s", node->data.type_spec.name);
        }
        printf("\n");
        if (node->data.type_spec.spec) {
            ast_print(node->data.type_spec.spec, indent + 1);
        }
        break;
    case AST_STRUCT_SPEC:
    case AST_UNION_SPEC:
        if (node->data.struct_spec.tag) {
            printf(": %s\n", node->data.struct_spec.tag);
        } else {
            printf("\n");
        }
        if (node->data.struct_spec.members) {
            print_indent(indent + 1); printf("members:\n");
            print_list(node->data.struct_spec.members, indent + 2);
        }
        break;
    case AST_ENUM_SPEC:
        if (node->data.enum_spec.tag) {
            printf(": %s\n", node->data.enum_spec.tag);
        } else {
            printf("\n");
        }
        if (node->data.enum_spec.enumerators) {
            print_indent(indent + 1); printf("enumerators:\n");
            print_list(node->data.enum_spec.enumerators, indent + 2);
        }
        break;
    case AST_ENUMERATOR:
        printf(": %s", node->data.enumerator.name ? node->data.enumerator.name : "");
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
        if (node->data.type_name.specs && node->data.type_name.specs->count > 0) {
            print_list(node->data.type_name.specs, indent + 1);
        }
        if (node->data.type_name.abstract_decl) {
            ast_print(node->data.type_name.abstract_decl, indent + 1);
        }
        break;
    case AST_INIT_LIST:
        printf("\n");
        print_list(node->data.init_list.items, indent + 1);
        break;
    case AST_DESIGNATION:
        printf("\n");
        if (node->data.designation.designators && node->data.designation.designators->count > 0) {
            print_indent(indent + 1); printf("designators:\n");
            print_list(node->data.designation.designators, indent + 2);
        }
        print_indent(indent + 1); printf("init:\n");
        ast_print(node->data.designation.initializer, indent + 2);
        break;
    case AST_DESIGNATOR:
        if (node->data.designator.is_field) {
            printf(": .%s\n", node->data.designator.field ? node->data.designator.field : "");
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
        if (node->data.expr_stmt.expr) {
            ast_print(node->data.expr_stmt.expr, indent + 1);
        }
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
        printf(": %s\n", node->data.goto_stmt.label ? node->data.goto_stmt.label : "");
        break;
    case AST_RETURN:
        printf("\n");
        if (node->data.return_stmt.value) {
            ast_print(node->data.return_stmt.value, indent + 1);
        }
        break;
    case AST_LABELED:
        printf(": %s\n", node->data.labeled_stmt.label ? node->data.labeled_stmt.label : "");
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
    case AST_STRUCT_DECL:
        printf("\n");
        if (node->data.struct_decl.specs && node->data.struct_decl.specs->count > 0) {
            print_indent(indent + 1); printf("specs:\n");
            print_list(node->data.struct_decl.specs, indent + 2);
        }
        if (node->data.struct_decl.declarators && node->data.struct_decl.declarators->count > 0) {
            print_indent(indent + 1); printf("declarators:\n");
            print_list(node->data.struct_decl.declarators, indent + 2);
        }
        break;
    case AST_FIELD_DECL:
        printf("\n");
        if (node->data.field_decl.declarator) {
            ast_print(node->data.field_decl.declarator, indent + 1);
        }
        if (node->data.field_decl.bitfield) {
            print_indent(indent + 1); printf("bits:\n");
            ast_print(node->data.field_decl.bitfield, indent + 2);
        }
        break;
    case AST_PARAM_LIST:
        printf("%s\n", node->data.param_list.is_variadic ? " (variadic)" : "");
        print_list(node->data.param_list.params, indent + 1);
        break;
    case AST_CONTINUE:
    case AST_BREAK:
    case AST_EMPTY_STMT:
    case AST_ELLIPSIS_PARAM:
    case AST_FUNC_SPEC:
        printf("\n");
        break;
    default:
        printf("\n");
        break;
    }
}
