/*
 * ast.c - AST node implementation for JavaScript ES5.1 parser
 */

#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include "ast.h"

/* Line number tracking from lexer */
extern int lex_lineno;

/* Allocate a new AST node */
static AstNode *alloc_node(AstKind kind)
{
    AstNode *node = calloc(1, sizeof(AstNode));
    if (!node) {
        fprintf(stderr, "Out of memory\n");
        exit(1);
    }
    node->kind = kind;
    node->lineno = lex_lineno;
    return node;
}

/* List operations */
AstList *ast_list_new(void)
{
    AstList *list = calloc(1, sizeof(AstList));
    if (!list) {
        fprintf(stderr, "Out of memory\n");
        exit(1);
    }
    return list;
}

void ast_list_append(AstList *list, AstNode *node)
{
    if (list->count >= list->capacity) {
        int new_cap = list->capacity ? list->capacity * 2 : 4;
        AstNode **new_items = realloc(list->items, new_cap * sizeof(AstNode *));
        if (!new_items) {
            fprintf(stderr, "Out of memory\n");
            exit(1);
        }
        list->items = new_items;
        list->capacity = new_cap;
    }
    list->items[list->count++] = node;
}

AstList *ast_list_single(AstNode *node)
{
    AstList *list = ast_list_new();
    ast_list_append(list, node);
    return list;
}

/* Node constructors - Literals */
AstNode *ast_null(void)
{
    return alloc_node(AST_NULL);
}

AstNode *ast_bool(int value)
{
    AstNode *node = alloc_node(AST_BOOL);
    node->data.bool_lit.value = value;
    return node;
}

AstNode *ast_num(double value, char *raw)
{
    AstNode *node = alloc_node(AST_NUM);
    node->data.num_lit.value = value;
    node->data.num_lit.raw = raw;
    return node;
}

AstNode *ast_str(char *value)
{
    AstNode *node = alloc_node(AST_STR);
    node->data.str_lit.value = value;
    return node;
}

AstNode *ast_regexp(char *pattern, char *flags)
{
    AstNode *node = alloc_node(AST_REGEXP);
    node->data.regexp_lit.pattern = pattern;
    node->data.regexp_lit.flags = flags;
    return node;
}

AstNode *ast_ident(char *name)
{
    AstNode *node = alloc_node(AST_IDENT);
    node->data.ident.name = name;
    return node;
}

AstNode *ast_this(void)
{
    return alloc_node(AST_THIS);
}

/* Node constructors - Expressions */
AstNode *ast_binop(Operator op, AstNode *left, AstNode *right)
{
    AstNode *node = alloc_node(AST_BINOP);
    node->data.binop.op = op;
    node->data.binop.left = left;
    node->data.binop.right = right;
    return node;
}

AstNode *ast_unaryop(Operator op, AstNode *operand)
{
    AstNode *node = alloc_node(AST_UNARYOP);
    node->data.unaryop.op = op;
    node->data.unaryop.operand = operand;
    return node;
}

AstNode *ast_assign(Operator op, AstNode *left, AstNode *right)
{
    AstNode *node = alloc_node(AST_ASSIGN);
    node->data.assign.op = op;
    node->data.assign.left = left;
    node->data.assign.right = right;
    return node;
}

AstNode *ast_ternary(AstNode *cond, AstNode *then_expr, AstNode *else_expr)
{
    AstNode *node = alloc_node(AST_TERNARY);
    node->data.ternary.cond = cond;
    node->data.ternary.then_expr = then_expr;
    node->data.ternary.else_expr = else_expr;
    return node;
}

AstNode *ast_call(AstNode *callee, AstList *args)
{
    AstNode *node = alloc_node(AST_CALL);
    node->data.call.callee = callee;
    node->data.call.args = args ? args : ast_list_new();
    return node;
}

AstNode *ast_new(AstNode *callee, AstList *args)
{
    AstNode *node = alloc_node(AST_NEW);
    node->data.new_expr.callee = callee;
    node->data.new_expr.args = args ? args : ast_list_new();
    return node;
}

AstNode *ast_member(AstNode *object, char *property)
{
    AstNode *node = alloc_node(AST_MEMBER);
    node->data.member.object = object;
    node->data.member.property = property;
    return node;
}

AstNode *ast_subscript(AstNode *object, AstNode *index)
{
    AstNode *node = alloc_node(AST_SUBSCRIPT);
    node->data.subscript.object = object;
    node->data.subscript.index = index;
    return node;
}

AstNode *ast_array(AstList *elements)
{
    AstNode *node = alloc_node(AST_ARRAY);
    node->data.array.elements = elements ? elements : ast_list_new();
    return node;
}

AstNode *ast_object(AstList *properties)
{
    AstNode *node = alloc_node(AST_OBJECT);
    node->data.object.properties = properties ? properties : ast_list_new();
    return node;
}

AstNode *ast_prop(PropKind kind, AstNode *key, AstNode *value)
{
    AstNode *node = alloc_node(AST_PROP);
    node->data.prop.kind = kind;
    node->data.prop.key = key;
    node->data.prop.value = value;
    return node;
}

AstNode *ast_seq(AstList *exprs)
{
    AstNode *node = alloc_node(AST_SEQ);
    node->data.seq.exprs = exprs;
    return node;
}

AstNode *ast_func_expr(char *name, AstList *params, AstNode *body)
{
    AstNode *node = alloc_node(AST_FUNC_EXPR);
    node->data.func.name = name;
    node->data.func.params = params ? params : ast_list_new();
    node->data.func.body = body;
    return node;
}

/* Node constructors - Statements */
AstNode *ast_block(AstList *stmts)
{
    AstNode *node = alloc_node(AST_BLOCK);
    node->data.block.stmts = stmts ? stmts : ast_list_new();
    return node;
}

AstNode *ast_var(AstList *decls)
{
    AstNode *node = alloc_node(AST_VAR);
    node->data.var.decls = decls;
    return node;
}

AstNode *ast_vardecl(char *name, AstNode *init)
{
    AstNode *node = alloc_node(AST_VARDECL);
    node->data.vardecl.name = name;
    node->data.vardecl.init = init;
    return node;
}

AstNode *ast_empty(void)
{
    return alloc_node(AST_EMPTY);
}

AstNode *ast_expr_stmt(AstNode *expr)
{
    AstNode *node = alloc_node(AST_EXPR_STMT);
    node->data.expr_stmt.expr = expr;
    return node;
}

AstNode *ast_if(AstNode *cond, AstNode *then_stmt, AstNode *else_stmt)
{
    AstNode *node = alloc_node(AST_IF);
    node->data.if_stmt.cond = cond;
    node->data.if_stmt.then_stmt = then_stmt;
    node->data.if_stmt.else_stmt = else_stmt;
    return node;
}

AstNode *ast_while(AstNode *cond, AstNode *body)
{
    AstNode *node = alloc_node(AST_WHILE);
    node->data.while_stmt.cond = cond;
    node->data.while_stmt.body = body;
    return node;
}

AstNode *ast_do_while(AstNode *body, AstNode *cond)
{
    AstNode *node = alloc_node(AST_DO_WHILE);
    node->data.do_while_stmt.body = body;
    node->data.do_while_stmt.cond = cond;
    return node;
}

AstNode *ast_for(AstNode *init, AstNode *cond, AstNode *update, AstNode *body)
{
    AstNode *node = alloc_node(AST_FOR);
    node->data.for_stmt.init = init;
    node->data.for_stmt.cond = cond;
    node->data.for_stmt.update = update;
    node->data.for_stmt.body = body;
    return node;
}

AstNode *ast_for_in(AstNode *left, AstNode *right, AstNode *body)
{
    AstNode *node = alloc_node(AST_FOR_IN);
    node->data.for_in_stmt.left = left;
    node->data.for_in_stmt.right = right;
    node->data.for_in_stmt.body = body;
    return node;
}

AstNode *ast_continue(char *label)
{
    AstNode *node = alloc_node(AST_CONTINUE);
    node->data.jump.label = label;
    return node;
}

AstNode *ast_break(char *label)
{
    AstNode *node = alloc_node(AST_BREAK);
    node->data.jump.label = label;
    return node;
}

AstNode *ast_return(AstNode *value)
{
    AstNode *node = alloc_node(AST_RETURN);
    node->data.return_stmt.value = value;
    return node;
}

AstNode *ast_with(AstNode *object, AstNode *body)
{
    AstNode *node = alloc_node(AST_WITH);
    node->data.with_stmt.object = object;
    node->data.with_stmt.body = body;
    return node;
}

AstNode *ast_switch(AstNode *expr, AstList *cases)
{
    AstNode *node = alloc_node(AST_SWITCH);
    node->data.switch_stmt.expr = expr;
    node->data.switch_stmt.cases = cases ? cases : ast_list_new();
    return node;
}

AstNode *ast_case(AstNode *test, AstList *stmts)
{
    AstNode *node = alloc_node(AST_CASE);
    node->data.case_clause.test = test;
    node->data.case_clause.stmts = stmts ? stmts : ast_list_new();
    return node;
}

AstNode *ast_default(AstList *stmts)
{
    AstNode *node = alloc_node(AST_DEFAULT);
    node->data.default_clause.stmts = stmts ? stmts : ast_list_new();
    return node;
}

AstNode *ast_throw(AstNode *value)
{
    AstNode *node = alloc_node(AST_THROW);
    node->data.throw_stmt.value = value;
    return node;
}

AstNode *ast_try(AstNode *block, AstNode *catch_clause, AstNode *finally_clause)
{
    AstNode *node = alloc_node(AST_TRY);
    node->data.try_stmt.block = block;
    node->data.try_stmt.catch_clause = catch_clause;
    node->data.try_stmt.finally_clause = finally_clause;
    return node;
}

AstNode *ast_catch(char *param, AstNode *body)
{
    AstNode *node = alloc_node(AST_CATCH);
    node->data.catch_clause.param = param;
    node->data.catch_clause.body = body;
    return node;
}

AstNode *ast_finally(AstNode *body)
{
    AstNode *node = alloc_node(AST_FINALLY);
    node->data.finally_clause.body = body;
    return node;
}

AstNode *ast_debugger(void)
{
    return alloc_node(AST_DEBUGGER);
}

AstNode *ast_label(char *label, AstNode *stmt)
{
    AstNode *node = alloc_node(AST_LABEL);
    node->data.label_stmt.label = label;
    node->data.label_stmt.stmt = stmt;
    return node;
}

/* Node constructors - Declarations */
AstNode *ast_func_decl(char *name, AstList *params, AstNode *body)
{
    AstNode *node = alloc_node(AST_FUNC_DECL);
    node->data.func.name = name;
    node->data.func.params = params ? params : ast_list_new();
    node->data.func.body = body;
    return node;
}

/* Node constructors - Top-level */
AstNode *ast_program(AstList *body)
{
    AstNode *node = alloc_node(AST_PROGRAM);
    node->data.program.body = body ? body : ast_list_new();
    return node;
}

/* Utility: get kind name */
const char *ast_kind_name(AstKind kind)
{
    static const char *names[] = {
        "NULL", "BOOL", "NUM", "STR", "REGEXP", "IDENT", "THIS",
        "BINOP", "UNARYOP", "ASSIGN", "TERNARY", "CALL", "NEW",
        "MEMBER", "SUBSCRIPT", "ARRAY", "OBJECT", "PROP", "SEQ", "FUNC_EXPR",
        "BLOCK", "VAR", "VARDECL", "EMPTY", "EXPR_STMT",
        "IF", "WHILE", "DO_WHILE", "FOR", "FOR_IN",
        "CONTINUE", "BREAK", "RETURN", "WITH",
        "SWITCH", "CASE", "DEFAULT", "THROW", "TRY", "CATCH", "FINALLY",
        "DEBUGGER", "LABEL",
        "FUNC_DECL", "PROGRAM"
    };
    if (kind < 0 || kind >= sizeof(names)/sizeof(names[0]))
        return "UNKNOWN";
    return names[kind];
}

/* Utility: get operator name */
const char *op_name(Operator op)
{
    static const char *names[] = {
        "+", "-", "*", "/", "%",
        "|", "^", "&", "<<", ">>", ">>>",
        "||", "&&", "!",
        "==", "!=", "===", "!==", "<", "<=", ">", ">=",
        "in", "instanceof",
        "typeof", "void", "delete",
        "-", "+", "~",
        "++pre", "--pre", "++post", "--post",
        "=", "+=", "-=", "*=", "/=", "%=",
        "<<=", ">>=", ">>>=", "&=", "|=", "^="
    };
    if (op < 0 || op >= sizeof(names)/sizeof(names[0]))
        return "?";
    return names[op];
}

/* Print indentation */
static void print_indent(int indent)
{
    for (int i = 0; i < indent; i++)
        printf("  ");
}

/* Print a list of nodes */
static void print_list(AstList *list, int indent)
{
    if (!list || list->count == 0) {
        printf("[]\n");
        return;
    }
    printf("[\n");
    for (int i = 0; i < list->count; i++) {
        print_indent(indent + 1);
        ast_print(list->items[i], indent + 1);
    }
    print_indent(indent);
    printf("]\n");
}

/* Print AST node */
void ast_print(AstNode *node, int indent)
{
    if (!node) {
        printf("(null)\n");
        return;
    }

    printf("%s", ast_kind_name(node->kind));

    switch (node->kind) {
    case AST_NULL:
    case AST_THIS:
    case AST_EMPTY:
    case AST_DEBUGGER:
        printf("\n");
        break;

    case AST_BOOL:
        printf(" %s\n", node->data.bool_lit.value ? "true" : "false");
        break;

    case AST_NUM:
        printf(" %g\n", node->data.num_lit.value);
        break;

    case AST_STR:
        printf(" \"%s\"\n", node->data.str_lit.value);
        break;

    case AST_REGEXP:
        printf(" /%s/%s\n", node->data.regexp_lit.pattern,
               node->data.regexp_lit.flags ? node->data.regexp_lit.flags : "");
        break;

    case AST_IDENT:
        printf(" %s\n", node->data.ident.name);
        break;

    case AST_BINOP:
        printf(" %s\n", op_name(node->data.binop.op));
        print_indent(indent + 1);
        printf("left: ");
        ast_print(node->data.binop.left, indent + 1);
        print_indent(indent + 1);
        printf("right: ");
        ast_print(node->data.binop.right, indent + 1);
        break;

    case AST_UNARYOP:
        printf(" %s\n", op_name(node->data.unaryop.op));
        print_indent(indent + 1);
        printf("operand: ");
        ast_print(node->data.unaryop.operand, indent + 1);
        break;

    case AST_ASSIGN:
        printf(" %s\n", op_name(node->data.assign.op));
        print_indent(indent + 1);
        printf("left: ");
        ast_print(node->data.assign.left, indent + 1);
        print_indent(indent + 1);
        printf("right: ");
        ast_print(node->data.assign.right, indent + 1);
        break;

    case AST_TERNARY:
        printf("\n");
        print_indent(indent + 1);
        printf("cond: ");
        ast_print(node->data.ternary.cond, indent + 1);
        print_indent(indent + 1);
        printf("then: ");
        ast_print(node->data.ternary.then_expr, indent + 1);
        print_indent(indent + 1);
        printf("else: ");
        ast_print(node->data.ternary.else_expr, indent + 1);
        break;

    case AST_CALL:
        printf("\n");
        print_indent(indent + 1);
        printf("callee: ");
        ast_print(node->data.call.callee, indent + 1);
        print_indent(indent + 1);
        printf("args: ");
        print_list(node->data.call.args, indent + 1);
        break;

    case AST_NEW:
        printf("\n");
        print_indent(indent + 1);
        printf("callee: ");
        ast_print(node->data.new_expr.callee, indent + 1);
        print_indent(indent + 1);
        printf("args: ");
        print_list(node->data.new_expr.args, indent + 1);
        break;

    case AST_MEMBER:
        printf(" .%s\n", node->data.member.property);
        print_indent(indent + 1);
        printf("object: ");
        ast_print(node->data.member.object, indent + 1);
        break;

    case AST_SUBSCRIPT:
        printf("\n");
        print_indent(indent + 1);
        printf("object: ");
        ast_print(node->data.subscript.object, indent + 1);
        print_indent(indent + 1);
        printf("index: ");
        ast_print(node->data.subscript.index, indent + 1);
        break;

    case AST_ARRAY:
        printf(" ");
        print_list(node->data.array.elements, indent);
        break;

    case AST_OBJECT:
        printf(" ");
        print_list(node->data.object.properties, indent);
        break;

    case AST_PROP:
        printf(" %s\n", node->data.prop.kind == PROP_GET ? "get" :
               node->data.prop.kind == PROP_SET ? "set" : "init");
        print_indent(indent + 1);
        printf("key: ");
        ast_print(node->data.prop.key, indent + 1);
        print_indent(indent + 1);
        printf("value: ");
        ast_print(node->data.prop.value, indent + 1);
        break;

    case AST_SEQ:
        printf(" ");
        print_list(node->data.seq.exprs, indent);
        break;

    case AST_FUNC_EXPR:
    case AST_FUNC_DECL:
        printf(" %s\n", node->data.func.name ? node->data.func.name : "(anonymous)");
        print_indent(indent + 1);
        printf("params: ");
        print_list(node->data.func.params, indent + 1);
        print_indent(indent + 1);
        printf("body: ");
        ast_print(node->data.func.body, indent + 1);
        break;

    case AST_BLOCK:
        printf(" ");
        print_list(node->data.block.stmts, indent);
        break;

    case AST_VAR:
        printf(" ");
        print_list(node->data.var.decls, indent);
        break;

    case AST_VARDECL:
        printf(" %s\n", node->data.vardecl.name);
        if (node->data.vardecl.init) {
            print_indent(indent + 1);
            printf("init: ");
            ast_print(node->data.vardecl.init, indent + 1);
        }
        break;

    case AST_EXPR_STMT:
        printf("\n");
        print_indent(indent + 1);
        ast_print(node->data.expr_stmt.expr, indent + 1);
        break;

    case AST_IF:
        printf("\n");
        print_indent(indent + 1);
        printf("cond: ");
        ast_print(node->data.if_stmt.cond, indent + 1);
        print_indent(indent + 1);
        printf("then: ");
        ast_print(node->data.if_stmt.then_stmt, indent + 1);
        if (node->data.if_stmt.else_stmt) {
            print_indent(indent + 1);
            printf("else: ");
            ast_print(node->data.if_stmt.else_stmt, indent + 1);
        }
        break;

    case AST_WHILE:
        printf("\n");
        print_indent(indent + 1);
        printf("cond: ");
        ast_print(node->data.while_stmt.cond, indent + 1);
        print_indent(indent + 1);
        printf("body: ");
        ast_print(node->data.while_stmt.body, indent + 1);
        break;

    case AST_DO_WHILE:
        printf("\n");
        print_indent(indent + 1);
        printf("body: ");
        ast_print(node->data.do_while_stmt.body, indent + 1);
        print_indent(indent + 1);
        printf("cond: ");
        ast_print(node->data.do_while_stmt.cond, indent + 1);
        break;

    case AST_FOR:
        printf("\n");
        print_indent(indent + 1);
        printf("init: ");
        ast_print(node->data.for_stmt.init, indent + 1);
        print_indent(indent + 1);
        printf("cond: ");
        ast_print(node->data.for_stmt.cond, indent + 1);
        print_indent(indent + 1);
        printf("update: ");
        ast_print(node->data.for_stmt.update, indent + 1);
        print_indent(indent + 1);
        printf("body: ");
        ast_print(node->data.for_stmt.body, indent + 1);
        break;

    case AST_FOR_IN:
        printf("\n");
        print_indent(indent + 1);
        printf("left: ");
        ast_print(node->data.for_in_stmt.left, indent + 1);
        print_indent(indent + 1);
        printf("right: ");
        ast_print(node->data.for_in_stmt.right, indent + 1);
        print_indent(indent + 1);
        printf("body: ");
        ast_print(node->data.for_in_stmt.body, indent + 1);
        break;

    case AST_CONTINUE:
    case AST_BREAK:
        if (node->data.jump.label)
            printf(" %s", node->data.jump.label);
        printf("\n");
        break;

    case AST_RETURN:
        printf("\n");
        if (node->data.return_stmt.value) {
            print_indent(indent + 1);
            printf("value: ");
            ast_print(node->data.return_stmt.value, indent + 1);
        }
        break;

    case AST_WITH:
        printf("\n");
        print_indent(indent + 1);
        printf("object: ");
        ast_print(node->data.with_stmt.object, indent + 1);
        print_indent(indent + 1);
        printf("body: ");
        ast_print(node->data.with_stmt.body, indent + 1);
        break;

    case AST_SWITCH:
        printf("\n");
        print_indent(indent + 1);
        printf("expr: ");
        ast_print(node->data.switch_stmt.expr, indent + 1);
        print_indent(indent + 1);
        printf("cases: ");
        print_list(node->data.switch_stmt.cases, indent + 1);
        break;

    case AST_CASE:
        printf("\n");
        print_indent(indent + 1);
        printf("test: ");
        ast_print(node->data.case_clause.test, indent + 1);
        print_indent(indent + 1);
        printf("stmts: ");
        print_list(node->data.case_clause.stmts, indent + 1);
        break;

    case AST_DEFAULT:
        printf("\n");
        print_indent(indent + 1);
        printf("stmts: ");
        print_list(node->data.default_clause.stmts, indent + 1);
        break;

    case AST_THROW:
        printf("\n");
        print_indent(indent + 1);
        printf("value: ");
        ast_print(node->data.throw_stmt.value, indent + 1);
        break;

    case AST_TRY:
        printf("\n");
        print_indent(indent + 1);
        printf("block: ");
        ast_print(node->data.try_stmt.block, indent + 1);
        if (node->data.try_stmt.catch_clause) {
            print_indent(indent + 1);
            printf("catch: ");
            ast_print(node->data.try_stmt.catch_clause, indent + 1);
        }
        if (node->data.try_stmt.finally_clause) {
            print_indent(indent + 1);
            printf("finally: ");
            ast_print(node->data.try_stmt.finally_clause, indent + 1);
        }
        break;

    case AST_CATCH:
        printf(" (%s)\n", node->data.catch_clause.param);
        print_indent(indent + 1);
        printf("body: ");
        ast_print(node->data.catch_clause.body, indent + 1);
        break;

    case AST_FINALLY:
        printf("\n");
        print_indent(indent + 1);
        printf("body: ");
        ast_print(node->data.finally_clause.body, indent + 1);
        break;

    case AST_LABEL:
        printf(" %s\n", node->data.label_stmt.label);
        print_indent(indent + 1);
        printf("stmt: ");
        ast_print(node->data.label_stmt.stmt, indent + 1);
        break;

    case AST_PROGRAM:
        printf(" ");
        print_list(node->data.program.body, indent);
        break;
    }
}
