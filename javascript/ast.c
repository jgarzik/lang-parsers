/*
 * ast.c - AST implementation, memory cleanup, and printers for ES5.1
 */

#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include "ast.h"

/* ========== Allocation Helpers ========== */

static AstNode *alloc_node(AstKind kind) {
    AstNode *node = (AstNode *)calloc(1, sizeof(AstNode));
    if (!node) {
        fprintf(stderr, "Out of memory\n");
        exit(1);
    }
    node->kind = kind;
    node->lineno = lex_lineno;
    return node;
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

/* ========== List Operations ========== */

AstList *ast_list_new(void) {
    AstList *list = (AstList *)calloc(1, sizeof(AstList));
    if (!list) {
        fprintf(stderr, "Out of memory\n");
        exit(1);
    }
    return list;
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

void ast_list_append_list(AstList *dst, AstList *src) {
    if (!dst || !src)
        return;
    for (int i = 0; i < src->count; i++)
        ast_list_append(dst, src->items[i]);
    free(src->items);
    free(src);
}

AstList *ast_list_single(AstNode *node) {
    AstList *list = ast_list_new();
    ast_list_append(list, node);
    return list;
}

void ast_list_free(AstList *list) {
    if (!list)
        return;
    for (int i = 0; i < list->count; i++)
        ast_free(list->items[i]);
    free(list->items);
    free(list);
}

/* ========== Constructors ========== */

AstNode *ast_null(void) { return alloc_node(AST_NULL); }
AstNode *ast_elision(void) { return alloc_node(AST_ELISION); }
AstNode *ast_this(void) { return alloc_node(AST_THIS); }
AstNode *ast_empty(void) { return alloc_node(AST_EMPTY); }
AstNode *ast_debugger(void) { return alloc_node(AST_DEBUGGER); }

AstNode *ast_bool(int value) {
    AstNode *n = alloc_node(AST_BOOL);
    n->data.bool_lit.value = value ? 1 : 0;
    return n;
}

AstNode *ast_num(double value, const char *raw) {
    AstNode *n = alloc_node(AST_NUM);
    n->data.num_lit.value = value;
    n->data.num_lit.raw = dup_str(raw);
    return n;
}

AstNode *ast_str(const char *value) {
    AstNode *n = alloc_node(AST_STR);
    n->data.str_lit.value = dup_str(value);
    return n;
}

AstNode *ast_regexp(const char *pattern, const char *flags) {
    AstNode *n = alloc_node(AST_REGEXP);
    n->data.regexp_lit.pattern = dup_str(pattern);
    n->data.regexp_lit.flags = dup_str(flags);
    return n;
}

AstNode *ast_ident(const char *name) {
    AstNode *n = alloc_node(AST_IDENT);
    n->data.ident.name = dup_str(name);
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

AstNode *ast_assign(Operator op, AstNode *left, AstNode *right) {
    AstNode *n = alloc_node(AST_ASSIGN);
    n->data.assign.op = op;
    n->data.assign.left = left;
    n->data.assign.right = right;
    return n;
}

AstNode *ast_ternary(AstNode *cond, AstNode *then_expr, AstNode *else_expr) {
    AstNode *n = alloc_node(AST_TERNARY);
    n->data.ternary.cond = cond;
    n->data.ternary.then_expr = then_expr;
    n->data.ternary.else_expr = else_expr;
    return n;
}

AstNode *ast_call(AstNode *callee, AstList *args) {
    AstNode *n = alloc_node(AST_CALL);
    n->data.call.callee = callee;
    n->data.call.args = args ? args : ast_list_new();
    return n;
}

AstNode *ast_new(AstNode *callee, AstList *args) {
    AstNode *n = alloc_node(AST_NEW);
    n->data.new_expr.callee = callee;
    n->data.new_expr.args = args;
    return n;
}

AstNode *ast_member(AstNode *object, const char *property) {
    AstNode *n = alloc_node(AST_MEMBER);
    n->data.member.object = object;
    n->data.member.property = dup_str(property);
    return n;
}

AstNode *ast_subscript(AstNode *object, AstNode *index) {
    AstNode *n = alloc_node(AST_SUBSCRIPT);
    n->data.subscript.object = object;
    n->data.subscript.index = index;
    return n;
}

AstNode *ast_array(AstList *elements) {
    AstNode *n = alloc_node(AST_ARRAY);
    n->data.array.elements = elements ? elements : ast_list_new();
    return n;
}

AstNode *ast_object(AstList *properties) {
    AstNode *n = alloc_node(AST_OBJECT);
    n->data.object.properties = properties ? properties : ast_list_new();
    return n;
}

AstNode *ast_prop(PropKind kind, AstNode *key, AstNode *value) {
    AstNode *n = alloc_node(AST_PROP);
    n->data.prop.kind = kind;
    n->data.prop.key = key;
    n->data.prop.value = value;
    return n;
}

AstNode *ast_seq(AstList *exprs) {
    AstNode *n = alloc_node(AST_SEQ);
    n->data.seq.exprs = exprs ? exprs : ast_list_new();
    return n;
}

AstNode *ast_func_expr(const char *name, AstList *params, AstNode *body) {
    AstNode *n = alloc_node(AST_FUNC_EXPR);
    n->data.func.name = dup_str(name);
    n->data.func.params = params ? params : ast_list_new();
    n->data.func.body = body;
    return n;
}

AstNode *ast_func_decl(const char *name, AstList *params, AstNode *body) {
    AstNode *n = alloc_node(AST_FUNC_DECL);
    n->data.func.name = dup_str(name);
    n->data.func.params = params ? params : ast_list_new();
    n->data.func.body = body;
    return n;
}

AstNode *ast_block(AstList *stmts) {
    AstNode *n = alloc_node(AST_BLOCK);
    n->data.block.stmts = stmts ? stmts : ast_list_new();
    return n;
}

AstNode *ast_var(AstList *decls) {
    AstNode *n = alloc_node(AST_VAR);
    n->data.var.decls = decls ? decls : ast_list_new();
    return n;
}

AstNode *ast_vardecl(const char *name, AstNode *init) {
    AstNode *n = alloc_node(AST_VARDECL);
    n->data.vardecl.name = dup_str(name);
    n->data.vardecl.init = init;
    return n;
}

AstNode *ast_expr_stmt(AstNode *expr) {
    AstNode *n = alloc_node(AST_EXPR_STMT);
    n->data.expr_stmt.expr = expr;
    return n;
}

AstNode *ast_if(AstNode *cond, AstNode *then_stmt, AstNode *else_stmt) {
    AstNode *n = alloc_node(AST_IF);
    n->data.if_stmt.cond = cond;
    n->data.if_stmt.then_stmt = then_stmt;
    n->data.if_stmt.else_stmt = else_stmt;
    return n;
}

AstNode *ast_while(AstNode *cond, AstNode *body) {
    AstNode *n = alloc_node(AST_WHILE);
    n->data.while_stmt.cond = cond;
    n->data.while_stmt.body = body;
    return n;
}

AstNode *ast_do_while(AstNode *body, AstNode *cond) {
    AstNode *n = alloc_node(AST_DO_WHILE);
    n->data.do_while_stmt.body = body;
    n->data.do_while_stmt.cond = cond;
    return n;
}

AstNode *ast_for(AstNode *init, AstNode *cond,
                 AstNode *update, AstNode *body) {
    AstNode *n = alloc_node(AST_FOR);
    n->data.for_stmt.init = init;
    n->data.for_stmt.cond = cond;
    n->data.for_stmt.update = update;
    n->data.for_stmt.body = body;
    return n;
}

AstNode *ast_for_in(AstNode *left, AstNode *right, AstNode *body) {
    AstNode *n = alloc_node(AST_FOR_IN);
    n->data.for_in_stmt.left = left;
    n->data.for_in_stmt.right = right;
    n->data.for_in_stmt.body = body;
    return n;
}

AstNode *ast_continue(const char *label) {
    AstNode *n = alloc_node(AST_CONTINUE);
    n->data.jump.label = dup_str(label);
    return n;
}

AstNode *ast_break(const char *label) {
    AstNode *n = alloc_node(AST_BREAK);
    n->data.jump.label = dup_str(label);
    return n;
}

AstNode *ast_return(AstNode *value) {
    AstNode *n = alloc_node(AST_RETURN);
    n->data.return_stmt.value = value;
    return n;
}

AstNode *ast_with(AstNode *object, AstNode *body) {
    AstNode *n = alloc_node(AST_WITH);
    n->data.with_stmt.object = object;
    n->data.with_stmt.body = body;
    return n;
}

AstNode *ast_switch(AstNode *expr, AstList *cases) {
    AstNode *n = alloc_node(AST_SWITCH);
    n->data.switch_stmt.expr = expr;
    n->data.switch_stmt.cases = cases ? cases : ast_list_new();
    return n;
}

AstNode *ast_case(AstNode *test, AstList *stmts) {
    AstNode *n = alloc_node(AST_CASE);
    n->data.case_clause.test = test;
    n->data.case_clause.stmts = stmts ? stmts : ast_list_new();
    return n;
}

AstNode *ast_default(AstList *stmts) {
    AstNode *n = alloc_node(AST_DEFAULT);
    n->data.default_clause.stmts = stmts ? stmts : ast_list_new();
    return n;
}

AstNode *ast_throw(AstNode *value) {
    AstNode *n = alloc_node(AST_THROW);
    n->data.throw_stmt.value = value;
    return n;
}

AstNode *ast_try(AstNode *block, AstNode *catch_clause,
                 AstNode *finally_clause) {
    AstNode *n = alloc_node(AST_TRY);
    n->data.try_stmt.block = block;
    n->data.try_stmt.catch_clause = catch_clause;
    n->data.try_stmt.finally_clause = finally_clause;
    return n;
}

AstNode *ast_catch(const char *param, AstNode *body) {
    AstNode *n = alloc_node(AST_CATCH);
    n->data.catch_clause.param = dup_str(param);
    n->data.catch_clause.body = body;
    return n;
}

AstNode *ast_finally(AstNode *body) {
    AstNode *n = alloc_node(AST_FINALLY);
    n->data.finally_clause.body = body;
    return n;
}

AstNode *ast_label(const char *label, AstNode *stmt) {
    AstNode *n = alloc_node(AST_LABEL);
    n->data.label_stmt.label = dup_str(label);
    n->data.label_stmt.stmt = stmt;
    return n;
}

AstNode *ast_program(AstList *body) {
    AstNode *n = alloc_node(AST_PROGRAM);
    n->data.program.body = body ? body : ast_list_new();
    return n;
}

/* ========== Memory Cleanup ========== */

void ast_free(AstNode *node) {
    if (!node)
        return;

    switch (node->kind) {
    case AST_NULL:
    case AST_ELISION:
    case AST_BOOL:
    case AST_THIS:
    case AST_EMPTY:
    case AST_DEBUGGER:
        break;
    case AST_NUM:
        free(node->data.num_lit.raw);
        break;
    case AST_STR:
        free(node->data.str_lit.value);
        break;
    case AST_REGEXP:
        free(node->data.regexp_lit.pattern);
        free(node->data.regexp_lit.flags);
        break;
    case AST_IDENT:
        free(node->data.ident.name);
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
    case AST_TERNARY:
        ast_free(node->data.ternary.cond);
        ast_free(node->data.ternary.then_expr);
        ast_free(node->data.ternary.else_expr);
        break;
    case AST_CALL:
        ast_free(node->data.call.callee);
        ast_list_free(node->data.call.args);
        break;
    case AST_NEW:
        ast_free(node->data.new_expr.callee);
        ast_list_free(node->data.new_expr.args);
        break;
    case AST_MEMBER:
        ast_free(node->data.member.object);
        free(node->data.member.property);
        break;
    case AST_SUBSCRIPT:
        ast_free(node->data.subscript.object);
        ast_free(node->data.subscript.index);
        break;
    case AST_ARRAY:
        ast_list_free(node->data.array.elements);
        break;
    case AST_OBJECT:
        ast_list_free(node->data.object.properties);
        break;
    case AST_PROP:
        ast_free(node->data.prop.key);
        ast_free(node->data.prop.value);
        break;
    case AST_SEQ:
        ast_list_free(node->data.seq.exprs);
        break;
    case AST_FUNC_EXPR:
    case AST_FUNC_DECL:
        free(node->data.func.name);
        ast_list_free(node->data.func.params);
        ast_free(node->data.func.body);
        break;
    case AST_BLOCK:
        ast_list_free(node->data.block.stmts);
        break;
    case AST_VAR:
        ast_list_free(node->data.var.decls);
        break;
    case AST_VARDECL:
        free(node->data.vardecl.name);
        ast_free(node->data.vardecl.init);
        break;
    case AST_EXPR_STMT:
        ast_free(node->data.expr_stmt.expr);
        break;
    case AST_IF:
        ast_free(node->data.if_stmt.cond);
        ast_free(node->data.if_stmt.then_stmt);
        ast_free(node->data.if_stmt.else_stmt);
        break;
    case AST_WHILE:
        ast_free(node->data.while_stmt.cond);
        ast_free(node->data.while_stmt.body);
        break;
    case AST_DO_WHILE:
        ast_free(node->data.do_while_stmt.body);
        ast_free(node->data.do_while_stmt.cond);
        break;
    case AST_FOR:
        ast_free(node->data.for_stmt.init);
        ast_free(node->data.for_stmt.cond);
        ast_free(node->data.for_stmt.update);
        ast_free(node->data.for_stmt.body);
        break;
    case AST_FOR_IN:
        ast_free(node->data.for_in_stmt.left);
        ast_free(node->data.for_in_stmt.right);
        ast_free(node->data.for_in_stmt.body);
        break;
    case AST_CONTINUE:
    case AST_BREAK:
        free(node->data.jump.label);
        break;
    case AST_RETURN:
        ast_free(node->data.return_stmt.value);
        break;
    case AST_WITH:
        ast_free(node->data.with_stmt.object);
        ast_free(node->data.with_stmt.body);
        break;
    case AST_SWITCH:
        ast_free(node->data.switch_stmt.expr);
        ast_list_free(node->data.switch_stmt.cases);
        break;
    case AST_CASE:
        ast_free(node->data.case_clause.test);
        ast_list_free(node->data.case_clause.stmts);
        break;
    case AST_DEFAULT:
        ast_list_free(node->data.default_clause.stmts);
        break;
    case AST_THROW:
        ast_free(node->data.throw_stmt.value);
        break;
    case AST_TRY:
        ast_free(node->data.try_stmt.block);
        ast_free(node->data.try_stmt.catch_clause);
        ast_free(node->data.try_stmt.finally_clause);
        break;
    case AST_CATCH:
        free(node->data.catch_clause.param);
        ast_free(node->data.catch_clause.body);
        break;
    case AST_FINALLY:
        ast_free(node->data.finally_clause.body);
        break;
    case AST_LABEL:
        free(node->data.label_stmt.label);
        ast_free(node->data.label_stmt.stmt);
        break;
    case AST_PROGRAM:
        ast_list_free(node->data.program.body);
        break;
    }

    free(node);
}

/* ========== Name Tables ========== */

const char *ast_kind_name(AstKind kind) {
    switch (kind) {
    case AST_NULL:      return "NULL";
    case AST_ELISION:   return "ELISION";
    case AST_BOOL:      return "BOOL";
    case AST_NUM:       return "NUM";
    case AST_STR:       return "STR";
    case AST_REGEXP:    return "REGEXP";
    case AST_IDENT:     return "IDENT";
    case AST_THIS:      return "THIS";
    case AST_BINOP:     return "BINOP";
    case AST_UNARYOP:   return "UNARYOP";
    case AST_ASSIGN:    return "ASSIGN";
    case AST_TERNARY:   return "TERNARY";
    case AST_CALL:      return "CALL";
    case AST_NEW:       return "NEW";
    case AST_MEMBER:    return "MEMBER";
    case AST_SUBSCRIPT: return "SUBSCRIPT";
    case AST_ARRAY:     return "ARRAY";
    case AST_OBJECT:    return "OBJECT";
    case AST_PROP:      return "PROP";
    case AST_SEQ:       return "SEQ";
    case AST_FUNC_EXPR: return "FUNC_EXPR";
    case AST_BLOCK:     return "BLOCK";
    case AST_VAR:       return "VAR";
    case AST_VARDECL:   return "VARDECL";
    case AST_EMPTY:     return "EMPTY";
    case AST_EXPR_STMT: return "EXPR_STMT";
    case AST_IF:        return "IF";
    case AST_WHILE:     return "WHILE";
    case AST_DO_WHILE:  return "DO_WHILE";
    case AST_FOR:       return "FOR";
    case AST_FOR_IN:    return "FOR_IN";
    case AST_CONTINUE:  return "CONTINUE";
    case AST_BREAK:     return "BREAK";
    case AST_RETURN:    return "RETURN";
    case AST_WITH:      return "WITH";
    case AST_SWITCH:    return "SWITCH";
    case AST_CASE:      return "CASE";
    case AST_DEFAULT:   return "DEFAULT";
    case AST_THROW:     return "THROW";
    case AST_TRY:       return "TRY";
    case AST_CATCH:     return "CATCH";
    case AST_FINALLY:   return "FINALLY";
    case AST_DEBUGGER:  return "DEBUGGER";
    case AST_LABEL:     return "LABEL";
    case AST_FUNC_DECL: return "FUNC_DECL";
    case AST_PROGRAM:   return "PROGRAM";
    }
    return "UNKNOWN";
}

const char *op_name(Operator op) {
    switch (op) {
    case OP_ADD:         return "+";
    case OP_SUB:         return "-";
    case OP_MUL:         return "*";
    case OP_DIV:         return "/";
    case OP_MOD:         return "%";
    case OP_BITOR:       return "|";
    case OP_BITXOR:      return "^";
    case OP_BITAND:      return "&";
    case OP_SHL:         return "<<";
    case OP_SHR:         return ">>";
    case OP_USHR:        return ">>>";
    case OP_OR:          return "||";
    case OP_AND:         return "&&";
    case OP_NOT:         return "!";
    case OP_EQ:          return "==";
    case OP_NE:          return "!=";
    case OP_STRICTEQ:    return "===";
    case OP_STRICTNE:    return "!==";
    case OP_LT:          return "<";
    case OP_LE:          return "<=";
    case OP_GT:          return ">";
    case OP_GE:          return ">=";
    case OP_IN:          return "in";
    case OP_INSTANCEOF:  return "instanceof";
    case OP_TYPEOF:      return "typeof";
    case OP_VOID:        return "void";
    case OP_DELETE:      return "delete";
    case OP_NEG:         return "-";
    case OP_POS:         return "+";
    case OP_BITNOT:      return "~";
    case OP_PREINC:      return "++(pre)";
    case OP_PREDEC:      return "--(pre)";
    case OP_POSTINC:     return "++(post)";
    case OP_POSTDEC:     return "--(post)";
    case OP_ASSIGN:      return "=";
    case OP_ADD_ASSIGN:  return "+=";
    case OP_SUB_ASSIGN:  return "-=";
    case OP_MUL_ASSIGN:  return "*=";
    case OP_DIV_ASSIGN:  return "/=";
    case OP_MOD_ASSIGN:  return "%=";
    case OP_SHL_ASSIGN:  return "<<=";
    case OP_SHR_ASSIGN:  return ">>=";
    case OP_USHR_ASSIGN: return ">>>=";
    case OP_AND_ASSIGN:  return "&=";
    case OP_OR_ASSIGN:   return "|=";
    case OP_XOR_ASSIGN:  return "^=";
    }
    return "?";
}

/* ========== ASCII Tree Printer ========== */

static void print_indent(int indent) {
    for (int i = 0; i < indent; i++)
        printf("  ");
}

static void print_escaped(const char *s) {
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
    case AST_NULL:
    case AST_ELISION:
    case AST_THIS:
    case AST_EMPTY:
    case AST_DEBUGGER:
        printf("\n");
        break;
    case AST_BOOL:
        printf(": %s\n", node->data.bool_lit.value ? "true" : "false");
        break;
    case AST_NUM:
        printf(": %g\n", node->data.num_lit.value);
        break;
    case AST_STR:
        printf(": \"");
        print_escaped(node->data.str_lit.value);
        printf("\"\n");
        break;
    case AST_REGEXP:
        printf(": /%s/%s\n",
               node->data.regexp_lit.pattern ? node->data.regexp_lit.pattern : "",
               node->data.regexp_lit.flags ? node->data.regexp_lit.flags : "");
        break;
    case AST_IDENT:
        printf(": %s\n", node->data.ident.name ? node->data.ident.name : "");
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
        ast_print(node->data.assign.left, indent + 1);
        ast_print(node->data.assign.right, indent + 1);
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
    case AST_CALL:
        printf("\n");
        print_indent(indent + 1); printf("callee:\n");
        ast_print(node->data.call.callee, indent + 2);
        if (node->data.call.args && node->data.call.args->count > 0) {
            print_indent(indent + 1); printf("args:\n");
            print_list(node->data.call.args, indent + 2);
        }
        break;
    case AST_NEW:
        printf("\n");
        print_indent(indent + 1); printf("callee:\n");
        ast_print(node->data.new_expr.callee, indent + 2);
        if (node->data.new_expr.args && node->data.new_expr.args->count > 0) {
            print_indent(indent + 1); printf("args:\n");
            print_list(node->data.new_expr.args, indent + 2);
        }
        break;
    case AST_MEMBER:
        printf(": .%s\n",
               node->data.member.property ? node->data.member.property : "");
        ast_print(node->data.member.object, indent + 1);
        break;
    case AST_SUBSCRIPT:
        printf("\n");
        ast_print(node->data.subscript.object, indent + 1);
        ast_print(node->data.subscript.index, indent + 1);
        break;
    case AST_ARRAY:
        printf("\n");
        print_list(node->data.array.elements, indent + 1);
        break;
    case AST_OBJECT:
        printf("\n");
        print_list(node->data.object.properties, indent + 1);
        break;
    case AST_PROP:
        printf(": %s\n",
               node->data.prop.kind == PROP_GET ? "get" :
               (node->data.prop.kind == PROP_SET ? "set" : "init"));
        ast_print(node->data.prop.key, indent + 1);
        ast_print(node->data.prop.value, indent + 1);
        break;
    case AST_SEQ:
        printf("\n");
        print_list(node->data.seq.exprs, indent + 1);
        break;
    case AST_FUNC_EXPR:
    case AST_FUNC_DECL:
        if (node->data.func.name)
            printf(": %s\n", node->data.func.name);
        else
            printf("\n");
        if (node->data.func.params && node->data.func.params->count > 0) {
            print_indent(indent + 1); printf("params:\n");
            print_list(node->data.func.params, indent + 2);
        }
        print_indent(indent + 1); printf("body:\n");
        ast_print(node->data.func.body, indent + 2);
        break;
    case AST_BLOCK:
        printf("\n");
        print_list(node->data.block.stmts, indent + 1);
        break;
    case AST_VAR:
        printf("\n");
        print_list(node->data.var.decls, indent + 1);
        break;
    case AST_VARDECL:
        printf(": %s\n",
               node->data.vardecl.name ? node->data.vardecl.name : "");
        if (node->data.vardecl.init)
            ast_print(node->data.vardecl.init, indent + 1);
        break;
    case AST_EXPR_STMT:
        printf("\n");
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
        ast_print(node->data.do_while_stmt.body, indent + 2);
        print_indent(indent + 1); printf("cond:\n");
        ast_print(node->data.do_while_stmt.cond, indent + 2);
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
        if (node->data.for_stmt.update) {
            print_indent(indent + 1); printf("update:\n");
            ast_print(node->data.for_stmt.update, indent + 2);
        }
        print_indent(indent + 1); printf("body:\n");
        ast_print(node->data.for_stmt.body, indent + 2);
        break;
    case AST_FOR_IN:
        printf("\n");
        print_indent(indent + 1); printf("left:\n");
        ast_print(node->data.for_in_stmt.left, indent + 2);
        print_indent(indent + 1); printf("right:\n");
        ast_print(node->data.for_in_stmt.right, indent + 2);
        print_indent(indent + 1); printf("body:\n");
        ast_print(node->data.for_in_stmt.body, indent + 2);
        break;
    case AST_CONTINUE:
    case AST_BREAK:
        if (node->data.jump.label)
            printf(": %s\n", node->data.jump.label);
        else
            printf("\n");
        break;
    case AST_RETURN:
        printf("\n");
        if (node->data.return_stmt.value)
            ast_print(node->data.return_stmt.value, indent + 1);
        break;
    case AST_WITH:
        printf("\n");
        ast_print(node->data.with_stmt.object, indent + 1);
        ast_print(node->data.with_stmt.body, indent + 1);
        break;
    case AST_SWITCH:
        printf("\n");
        print_indent(indent + 1); printf("expr:\n");
        ast_print(node->data.switch_stmt.expr, indent + 2);
        print_indent(indent + 1); printf("cases:\n");
        print_list(node->data.switch_stmt.cases, indent + 2);
        break;
    case AST_CASE:
        printf("\n");
        print_indent(indent + 1); printf("test:\n");
        ast_print(node->data.case_clause.test, indent + 2);
        print_list(node->data.case_clause.stmts, indent + 1);
        break;
    case AST_DEFAULT:
        printf("\n");
        print_list(node->data.default_clause.stmts, indent + 1);
        break;
    case AST_THROW:
        printf("\n");
        ast_print(node->data.throw_stmt.value, indent + 1);
        break;
    case AST_TRY:
        printf("\n");
        ast_print(node->data.try_stmt.block, indent + 1);
        if (node->data.try_stmt.catch_clause)
            ast_print(node->data.try_stmt.catch_clause, indent + 1);
        if (node->data.try_stmt.finally_clause)
            ast_print(node->data.try_stmt.finally_clause, indent + 1);
        break;
    case AST_CATCH:
        printf(": %s\n",
               node->data.catch_clause.param ? node->data.catch_clause.param : "");
        ast_print(node->data.catch_clause.body, indent + 1);
        break;
    case AST_FINALLY:
        printf("\n");
        ast_print(node->data.finally_clause.body, indent + 1);
        break;
    case AST_LABEL:
        printf(": %s\n",
               node->data.label_stmt.label ? node->data.label_stmt.label : "");
        ast_print(node->data.label_stmt.stmt, indent + 1);
        break;
    case AST_PROGRAM:
        printf("\n");
        print_list(node->data.program.body, indent + 1);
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
    case AST_BOOL:
        fprintf(out, ": %s", node->data.bool_lit.value ? "true" : "false");
        break;
    case AST_NUM:
        fprintf(out, ": %g", node->data.num_lit.value);
        break;
    case AST_STR:
        fputs(": ", out);
        dot_escape(out, node->data.str_lit.value);
        break;
    case AST_REGEXP:
        fputs(": /", out);
        dot_escape(out, node->data.regexp_lit.pattern);
        fputc('/', out);
        dot_escape(out, node->data.regexp_lit.flags);
        break;
    case AST_IDENT:
        fputs(": ", out);
        dot_escape(out, node->data.ident.name);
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
        fputs(": .", out);
        dot_escape(out, node->data.member.property);
        break;
    case AST_FUNC_DECL:
    case AST_FUNC_EXPR:
        if (node->data.func.name) {
            fputs(": ", out);
            dot_escape(out, node->data.func.name);
        }
        break;
    case AST_VARDECL:
        fputs(": ", out);
        dot_escape(out, node->data.vardecl.name);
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
    case AST_TERNARY:
        dot_edge(out, id, node->data.ternary.cond, "cond", next_id);
        dot_edge(out, id, node->data.ternary.then_expr, "then", next_id);
        dot_edge(out, id, node->data.ternary.else_expr, "else", next_id);
        break;
    case AST_CALL:
        dot_edge(out, id, node->data.call.callee, "callee", next_id);
        dot_edge_list(out, id, node->data.call.args, "arg", next_id);
        break;
    case AST_NEW:
        dot_edge(out, id, node->data.new_expr.callee, "callee", next_id);
        dot_edge_list(out, id, node->data.new_expr.args, "arg", next_id);
        break;
    case AST_MEMBER:
        dot_edge(out, id, node->data.member.object, NULL, next_id);
        break;
    case AST_SUBSCRIPT:
        dot_edge(out, id, node->data.subscript.object, "obj", next_id);
        dot_edge(out, id, node->data.subscript.index, "idx", next_id);
        break;
    case AST_ARRAY:
        dot_edge_list(out, id, node->data.array.elements, NULL, next_id);
        break;
    case AST_OBJECT:
        dot_edge_list(out, id, node->data.object.properties, NULL, next_id);
        break;
    case AST_PROP:
        dot_edge(out, id, node->data.prop.key, "k", next_id);
        dot_edge(out, id, node->data.prop.value, "v", next_id);
        break;
    case AST_SEQ:
        dot_edge_list(out, id, node->data.seq.exprs, NULL, next_id);
        break;
    case AST_FUNC_EXPR:
    case AST_FUNC_DECL:
        dot_edge_list(out, id, node->data.func.params, "param", next_id);
        dot_edge(out, id, node->data.func.body, "body", next_id);
        break;
    case AST_BLOCK:
        dot_edge_list(out, id, node->data.block.stmts, NULL, next_id);
        break;
    case AST_VAR:
        dot_edge_list(out, id, node->data.var.decls, NULL, next_id);
        break;
    case AST_VARDECL:
        dot_edge(out, id, node->data.vardecl.init, "init", next_id);
        break;
    case AST_EXPR_STMT:
        dot_edge(out, id, node->data.expr_stmt.expr, NULL, next_id);
        break;
    case AST_IF:
        dot_edge(out, id, node->data.if_stmt.cond, "cond", next_id);
        dot_edge(out, id, node->data.if_stmt.then_stmt, "then", next_id);
        dot_edge(out, id, node->data.if_stmt.else_stmt, "else", next_id);
        break;
    case AST_WHILE:
        dot_edge(out, id, node->data.while_stmt.cond, "cond", next_id);
        dot_edge(out, id, node->data.while_stmt.body, "body", next_id);
        break;
    case AST_DO_WHILE:
        dot_edge(out, id, node->data.do_while_stmt.body, "body", next_id);
        dot_edge(out, id, node->data.do_while_stmt.cond, "cond", next_id);
        break;
    case AST_FOR:
        dot_edge(out, id, node->data.for_stmt.init, "init", next_id);
        dot_edge(out, id, node->data.for_stmt.cond, "cond", next_id);
        dot_edge(out, id, node->data.for_stmt.update, "upd", next_id);
        dot_edge(out, id, node->data.for_stmt.body, "body", next_id);
        break;
    case AST_FOR_IN:
        dot_edge(out, id, node->data.for_in_stmt.left, "lhs", next_id);
        dot_edge(out, id, node->data.for_in_stmt.right, "rhs", next_id);
        dot_edge(out, id, node->data.for_in_stmt.body, "body", next_id);
        break;
    case AST_RETURN:
        dot_edge(out, id, node->data.return_stmt.value, NULL, next_id);
        break;
    case AST_WITH:
        dot_edge(out, id, node->data.with_stmt.object, "obj", next_id);
        dot_edge(out, id, node->data.with_stmt.body, "body", next_id);
        break;
    case AST_SWITCH:
        dot_edge(out, id, node->data.switch_stmt.expr, "expr", next_id);
        dot_edge_list(out, id, node->data.switch_stmt.cases, "case", next_id);
        break;
    case AST_CASE:
        dot_edge(out, id, node->data.case_clause.test, "test", next_id);
        dot_edge_list(out, id, node->data.case_clause.stmts, NULL, next_id);
        break;
    case AST_DEFAULT:
        dot_edge_list(out, id, node->data.default_clause.stmts, NULL, next_id);
        break;
    case AST_THROW:
        dot_edge(out, id, node->data.throw_stmt.value, NULL, next_id);
        break;
    case AST_TRY:
        dot_edge(out, id, node->data.try_stmt.block, "try", next_id);
        dot_edge(out, id, node->data.try_stmt.catch_clause, "catch", next_id);
        dot_edge(out, id, node->data.try_stmt.finally_clause,
                 "finally", next_id);
        break;
    case AST_CATCH:
        dot_edge(out, id, node->data.catch_clause.body, NULL, next_id);
        break;
    case AST_FINALLY:
        dot_edge(out, id, node->data.finally_clause.body, NULL, next_id);
        break;
    case AST_LABEL:
        dot_edge(out, id, node->data.label_stmt.stmt, NULL, next_id);
        break;
    case AST_PROGRAM:
        dot_edge_list(out, id, node->data.program.body, NULL, next_id);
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
