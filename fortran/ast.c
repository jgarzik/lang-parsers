/*
 * ast.c - Fortran 90 AST implementation, memory cleanup, and printers
 */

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

/* ========== Constructors ========== */

AstNode *ast_int(long long value) {
    AstNode *n = alloc_node(AST_INT);
    n->data.int_val = value;
    return n;
}

AstNode *ast_real(double value) {
    AstNode *n = alloc_node(AST_REAL);
    n->data.real_val = value;
    return n;
}

AstNode *ast_complex(double re, double im) {
    AstNode *n = alloc_node(AST_COMPLEX);
    n->data.complex_val.re = re;
    n->data.complex_val.im = im;
    return n;
}

AstNode *ast_logical(int value) {
    AstNode *n = alloc_node(AST_LOGICAL);
    n->data.logical_val = value ? 1 : 0;
    return n;
}

AstNode *ast_string(const char *value) {
    AstNode *n = alloc_node(AST_STRING);
    n->data.str_val = dup_str(value);
    return n;
}

AstNode *ast_boz(char base, const char *digits) {
    AstNode *n = alloc_node(AST_BOZ);
    n->data.boz.base = base;
    n->data.boz.digits = dup_str(digits);
    return n;
}

AstNode *ast_name(const char *id) {
    AstNode *n = alloc_node(AST_NAME);
    n->data.name.id = dup_str(id);
    return n;
}

AstNode *ast_designator(AstNode *base, AstList *subscripts) {
    AstNode *n = alloc_node(AST_DESIGNATOR);
    n->data.designator.base = base;
    n->data.designator.subscripts = subscripts;
    return n;
}

AstNode *ast_member_access(AstNode *object, const char *component) {
    AstNode *n = alloc_node(AST_MEMBER_ACCESS);
    n->data.member.object = object;
    n->data.member.component = dup_str(component);
    return n;
}

AstNode *ast_substring(AstNode *base, AstNode *start, AstNode *end) {
    AstNode *n = alloc_node(AST_SUBSTRING);
    n->data.substring.base = base;
    n->data.substring.start = start;
    n->data.substring.end = end;
    return n;
}

AstNode *ast_binop(Operator op, AstNode *left, AstNode *right) {
    AstNode *n = alloc_node(AST_BINOP);
    n->data.binop.op = op;
    n->data.binop.left = left;
    n->data.binop.right = right;
    return n;
}

AstNode *ast_binop_defined(const char *op_str, AstNode *left, AstNode *right) {
    AstNode *n = alloc_node(AST_BINOP);
    n->data.binop.op = FOP_DEFINED;
    n->data.binop.defined_op = dup_str(op_str);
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

AstNode *ast_unaryop_defined(const char *op_str, AstNode *operand) {
    AstNode *n = alloc_node(AST_UNARYOP);
    n->data.unaryop.op = FOP_DEFINED;
    n->data.unaryop.defined_op = dup_str(op_str);
    n->data.unaryop.operand = operand;
    return n;
}

AstNode *ast_paren_expr(AstNode *expr) {
    AstNode *n = alloc_node(AST_PAREN_EXPR);
    n->data.paren.expr = expr;
    return n;
}

AstNode *ast_array_constructor(AstList *values) {
    AstNode *n = alloc_node(AST_ARRAY_CONSTRUCTOR);
    n->data.array_ctor.values = values;
    return n;
}

AstNode *ast_implied_do(AstList *items, const char *var,
                        AstNode *start, AstNode *end, AstNode *stride) {
    AstNode *n = alloc_node(AST_IMPLIED_DO);
    n->data.implied_do.items = items;
    n->data.implied_do.var = dup_str(var);
    n->data.implied_do.start = start;
    n->data.implied_do.end = end;
    n->data.implied_do.stride = stride;
    return n;
}

AstNode *ast_actual_arg(const char *keyword, AstNode *expr) {
    AstNode *n = alloc_node(AST_ACTUAL_ARG);
    n->data.actual_arg.keyword = dup_str(keyword);
    n->data.actual_arg.expr = expr;
    return n;
}

AstNode *ast_section_subscript(AstNode *lower, AstNode *upper,
                               AstNode *stride) {
    AstNode *n = alloc_node(AST_SECTION_SUBSCRIPT);
    n->data.section.lower = lower;
    n->data.section.upper = upper;
    n->data.section.stride = stride;
    return n;
}

AstNode *ast_intrinsic_type(IntrinsicTypeKind kind, AstNode *kind_sel,
                            AstNode *char_sel) {
    AstNode *n = alloc_node(AST_INTRINSIC_TYPE);
    n->data.intrinsic_type.type_kind = kind;
    n->data.intrinsic_type.kind_selector = kind_sel;
    n->data.intrinsic_type.char_selector = char_sel;
    return n;
}

AstNode *ast_derived_type_spec(const char *name) {
    AstNode *n = alloc_node(AST_DERIVED_TYPE_SPEC);
    n->data.derived_type_spec.name = dup_str(name);
    return n;
}

AstNode *ast_kind_selector(AstNode *kind_expr) {
    AstNode *n = alloc_node(AST_KIND_SELECTOR);
    n->data.kind_selector.kind_expr = kind_expr;
    return n;
}

AstNode *ast_char_selector(AstNode *len_expr, AstNode *kind_expr) {
    AstNode *n = alloc_node(AST_CHAR_SELECTOR);
    n->data.char_selector.len_expr = len_expr;
    n->data.char_selector.kind_expr = kind_expr;
    return n;
}

AstNode *ast_type_decl(AstNode *type_spec, AstList *attrs, AstList *entities) {
    AstNode *n = alloc_node(AST_TYPE_DECL);
    n->data.type_decl.type_spec = type_spec;
    n->data.type_decl.attrs = attrs;
    n->data.type_decl.entities = entities;
    return n;
}

AstNode *ast_attr_spec(AttributeKind attr, AstNode *detail) {
    AstNode *n = alloc_node(AST_ATTR_SPEC);
    n->data.attr_spec.attr = attr;
    n->data.attr_spec.detail = detail;
    return n;
}

AstNode *ast_entity_decl(const char *name, AstNode *array_spec,
                         AstNode *char_len, AstNode *init) {
    AstNode *n = alloc_node(AST_ENTITY_DECL);
    n->data.entity_decl.name = dup_str(name);
    n->data.entity_decl.array_spec = array_spec;
    n->data.entity_decl.char_len = char_len;
    n->data.entity_decl.init = init;
    return n;
}

AstNode *ast_array_spec(AstList *bounds) {
    AstNode *n = alloc_node(AST_ARRAY_SPEC);
    n->data.array_spec.bounds = bounds;
    return n;
}

AstNode *ast_data_set(AstList *objects, AstList *values) {
    AstNode *n = alloc_node(AST_DATA_SET);
    n->data.data_set.objects = objects;
    n->data.data_set.values = values;
    return n;
}

AstNode *ast_derived_type_def(const char *name, AstList *components) {
    AstNode *n = alloc_node(AST_DERIVED_TYPE_DEF);
    n->data.derived_type_def.name = dup_str(name);
    n->data.derived_type_def.components = components;
    return n;
}

AstNode *ast_component_def(AstNode *type_spec, AstList *attrs,
                           AstList *entities) {
    AstNode *n = alloc_node(AST_COMPONENT_DEF);
    n->data.type_decl.type_spec = type_spec;
    n->data.type_decl.attrs = attrs;
    n->data.type_decl.entities = entities;
    return n;
}

AstNode *ast_interface_block(AstNode *generic_spec, AstList *specs) {
    AstNode *n = alloc_node(AST_INTERFACE_BLOCK);
    n->data.interface_block.generic_spec = generic_spec;
    n->data.interface_block.specs = specs;
    return n;
}

AstNode *ast_generic_spec(GenericKind gkind, const char *name) {
    AstNode *n = alloc_node(AST_GENERIC_SPEC);
    n->data.generic_spec.gkind = gkind;
    n->data.generic_spec.name = dup_str(name);
    return n;
}

AstNode *ast_procedure_stmt(AstList *names) {
    AstNode *n = alloc_node(AST_PROCEDURE_STMT);
    n->data.list.stmts = names;
    return n;
}

AstNode *ast_program(const char *name, AstNode *spec_part,
                     AstNode *exec_part, AstList *contains) {
    AstNode *n = alloc_node(AST_PROGRAM);
    n->data.program.name = dup_str(name);
    n->data.program.spec_part = spec_part;
    n->data.program.exec_part = exec_part;
    n->data.program.contains = contains;
    return n;
}

AstNode *ast_module(const char *name, AstNode *spec_part, AstList *contains) {
    AstNode *n = alloc_node(AST_MODULE);
    n->data.module.name = dup_str(name);
    n->data.module.spec_part = spec_part;
    n->data.module.contains = contains;
    return n;
}

AstNode *ast_subroutine(const char *name, AstList *args, AstNode *spec_part,
                        AstNode *exec_part, AstList *contains,
                        bool is_recursive) {
    AstNode *n = alloc_node(AST_SUBROUTINE);
    n->data.subroutine.name = dup_str(name);
    n->data.subroutine.args = args;
    n->data.subroutine.spec_part = spec_part;
    n->data.subroutine.exec_part = exec_part;
    n->data.subroutine.contains = contains;
    n->data.subroutine.is_recursive = is_recursive;
    return n;
}

AstNode *ast_function(const char *name, AstList *args, AstNode *result_type,
                      const char *result_name, AstNode *spec_part,
                      AstNode *exec_part, AstList *contains,
                      bool is_recursive) {
    AstNode *n = alloc_node(AST_FUNCTION);
    n->data.function.name = dup_str(name);
    n->data.function.args = args;
    n->data.function.result_type = result_type;
    n->data.function.result_name = dup_str(result_name);
    n->data.function.spec_part = spec_part;
    n->data.function.exec_part = exec_part;
    n->data.function.contains = contains;
    n->data.function.is_recursive = is_recursive;
    return n;
}

AstNode *ast_block_data(const char *name, AstNode *spec_part) {
    AstNode *n = alloc_node(AST_BLOCK_DATA);
    n->data.block_data.name = dup_str(name);
    n->data.block_data.spec_part = spec_part;
    return n;
}

AstNode *ast_contains(AstList *subprograms) {
    AstNode *n = alloc_node(AST_CONTAINS);
    n->data.contains.subprograms = subprograms;
    return n;
}

AstNode *ast_use_stmt(const char *module_name, bool is_only, AstList *items) {
    AstNode *n = alloc_node(AST_USE_STMT);
    n->data.use_stmt.module_name = dup_str(module_name);
    n->data.use_stmt.is_only = is_only;
    n->data.use_stmt.items = items;
    return n;
}

AstNode *ast_rename(const char *local_name, const char *use_name) {
    AstNode *n = alloc_node(AST_RENAME);
    n->data.rename.local_name = dup_str(local_name);
    n->data.rename.use_name = dup_str(use_name);
    return n;
}

AstNode *ast_implicit_stmt(AstNode *type_spec, AstList *letter_specs) {
    AstNode *n = alloc_node(AST_IMPLICIT_STMT);
    n->data.implicit_stmt.type_spec = type_spec;
    n->data.implicit_stmt.letter_specs = letter_specs;
    return n;
}

AstNode *ast_implicit_none(void) { return alloc_node(AST_IMPLICIT_NONE); }

AstNode *ast_parameter_stmt(AstList *defs) {
    AstNode *n = alloc_node(AST_PARAMETER_STMT);
    n->data.list.stmts = defs;
    return n;
}

AstNode *ast_format_stmt(int label, const char *spec) {
    AstNode *n = alloc_node(AST_FORMAT_STMT);
    n->data.format_stmt.label = label;
    n->data.format_stmt.spec = dup_str(spec);
    return n;
}

AstNode *ast_include_stmt(const char *filename) {
    AstNode *n = alloc_node(AST_INCLUDE_STMT);
    n->data.str_val = dup_str(filename);
    return n;
}

AstNode *ast_entry_stmt(const char *name, AstList *args, const char *result) {
    AstNode *n = alloc_node(AST_ENTRY_STMT);
    n->data.entry_stmt.name = dup_str(name);
    n->data.entry_stmt.args = args;
    n->data.entry_stmt.result = dup_str(result);
    return n;
}

AstNode *ast_common_stmt(AstList *blocks) {
    AstNode *n = alloc_node(AST_COMMON_STMT);
    n->data.list.stmts = blocks;
    return n;
}

AstNode *ast_common_block(const char *name, AstList *objects) {
    AstNode *n = alloc_node(AST_COMMON_BLOCK);
    n->data.common_block.name = dup_str(name);
    n->data.common_block.objects = objects;
    return n;
}

AstNode *ast_equivalence_stmt(AstList *sets) {
    AstNode *n = alloc_node(AST_EQUIVALENCE_STMT);
    n->data.list.stmts = sets;
    return n;
}

AstNode *ast_data_stmt(AstList *sets) {
    AstNode *n = alloc_node(AST_DATA_STMT);
    n->data.list.stmts = sets;
    return n;
}

AstNode *ast_save_stmt(AstList *entities) {
    AstNode *n = alloc_node(AST_SAVE_STMT);
    n->data.list.stmts = entities;
    return n;
}

AstNode *ast_external_stmt(AstList *names) {
    AstNode *n = alloc_node(AST_EXTERNAL_STMT);
    n->data.list.stmts = names;
    return n;
}

AstNode *ast_intrinsic_stmt(AstList *names) {
    AstNode *n = alloc_node(AST_INTRINSIC_STMT);
    n->data.list.stmts = names;
    return n;
}

AstNode *ast_namelist_stmt(AstList *groups) {
    AstNode *n = alloc_node(AST_NAMELIST_STMT);
    n->data.list.stmts = groups;
    return n;
}

AstNode *ast_access_stmt(bool is_public, AstList *names) {
    AstNode *n = alloc_node(AST_ACCESS_STMT);
    n->data.access_stmt.is_public = is_public;
    n->data.access_stmt.names = names;
    return n;
}

AstNode *ast_assignment(AstNode *lhs, AstNode *rhs) {
    AstNode *n = alloc_node(AST_ASSIGNMENT);
    n->data.assign.lhs = lhs;
    n->data.assign.rhs = rhs;
    return n;
}

AstNode *ast_pointer_assignment(AstNode *lhs, AstNode *rhs) {
    AstNode *n = alloc_node(AST_POINTER_ASSIGNMENT);
    n->data.assign.lhs = lhs;
    n->data.assign.rhs = rhs;
    return n;
}

AstNode *ast_call_stmt(const char *name, AstList *args) {
    AstNode *n = alloc_node(AST_CALL_STMT);
    n->data.call_stmt.name = dup_str(name);
    n->data.call_stmt.args = args;
    return n;
}

AstNode *ast_return_stmt(AstNode *alt_return) {
    AstNode *n = alloc_node(AST_RETURN_STMT);
    n->data.expr_stmt.expr = alt_return;
    return n;
}

AstNode *ast_stop_stmt(AstNode *code) {
    AstNode *n = alloc_node(AST_STOP_STMT);
    n->data.expr_stmt.expr = code;
    return n;
}

AstNode *ast_pause_stmt(AstNode *code) {
    AstNode *n = alloc_node(AST_PAUSE_STMT);
    n->data.expr_stmt.expr = code;
    return n;
}

AstNode *ast_continue_stmt(void) { return alloc_node(AST_CONTINUE_STMT); }

AstNode *ast_cycle_stmt(const char *name) {
    AstNode *n = alloc_node(AST_CYCLE_STMT);
    n->data.name_stmt.name = dup_str(name);
    return n;
}

AstNode *ast_exit_stmt(const char *name) {
    AstNode *n = alloc_node(AST_EXIT_STMT);
    n->data.name_stmt.name = dup_str(name);
    return n;
}

AstNode *ast_if_stmt(AstNode *cond, AstNode *stmt) {
    AstNode *n = alloc_node(AST_IF_STMT);
    n->data.if_stmt.cond = cond;
    n->data.if_stmt.stmt = stmt;
    return n;
}

AstNode *ast_if_construct(const char *name, AstNode *cond,
                          AstNode *then_part, AstList *else_ifs,
                          AstNode *else_part) {
    AstNode *n = alloc_node(AST_IF_CONSTRUCT);
    n->data.if_construct.name = dup_str(name);
    n->data.if_construct.cond = cond;
    n->data.if_construct.then_part = then_part;
    n->data.if_construct.else_ifs = else_ifs;
    n->data.if_construct.else_part = else_part;
    return n;
}

AstNode *ast_else_if_block(AstNode *cond, AstNode *body) {
    AstNode *n = alloc_node(AST_ELSE_IF_BLOCK);
    n->data.else_if_block.cond = cond;
    n->data.else_if_block.body = body;
    return n;
}

AstNode *ast_arithmetic_if(AstNode *expr, int l1, int l2, int l3) {
    AstNode *n = alloc_node(AST_ARITHMETIC_IF);
    n->data.arith_if.expr = expr;
    n->data.arith_if.label_neg = l1;
    n->data.arith_if.label_zero = l2;
    n->data.arith_if.label_pos = l3;
    return n;
}

AstNode *ast_do_construct(const char *name, AstNode *control, AstNode *body) {
    AstNode *n = alloc_node(AST_DO_CONSTRUCT);
    n->data.do_construct.name = dup_str(name);
    n->data.do_construct.control = control;
    n->data.do_construct.body = body;
    return n;
}

AstNode *ast_do_while(AstNode *cond) {
    AstNode *n = alloc_node(AST_DO_WHILE);
    n->data.expr_stmt.expr = cond;
    return n;
}

AstNode *ast_do_control(const char *var, AstNode *start,
                        AstNode *end, AstNode *stride) {
    AstNode *n = alloc_node(AST_DO_CONTROL);
    n->data.do_control.var = dup_str(var);
    n->data.do_control.start = start;
    n->data.do_control.end = end;
    n->data.do_control.stride = stride;
    return n;
}

AstNode *ast_select_case(const char *name, AstNode *expr, AstList *cases) {
    AstNode *n = alloc_node(AST_SELECT_CASE);
    n->data.select_case.name = dup_str(name);
    n->data.select_case.expr = expr;
    n->data.select_case.cases = cases;
    return n;
}

AstNode *ast_case_block(AstNode *selector, AstNode *body) {
    AstNode *n = alloc_node(AST_CASE_BLOCK);
    n->data.case_block.selector = selector;
    n->data.case_block.body = body;
    return n;
}

AstNode *ast_case_selector(bool is_default, AstList *values) {
    AstNode *n = alloc_node(AST_CASE_SELECTOR);
    n->data.case_selector.is_default = is_default;
    n->data.case_selector.values = values;
    return n;
}

AstNode *ast_where_stmt(AstNode *mask, AstNode *stmt) {
    AstNode *n = alloc_node(AST_WHERE_STMT);
    n->data.if_stmt.cond = mask;
    n->data.if_stmt.stmt = stmt;
    return n;
}

AstNode *ast_where_construct(AstNode *mask, AstNode *body,
                             AstList *masked_elsewheres,
                             AstNode *elsewhere_body) {
    AstNode *n = alloc_node(AST_WHERE_CONSTRUCT);
    n->data.where_construct.mask = mask;
    n->data.where_construct.body = body;
    n->data.where_construct.masked_elsewheres = masked_elsewheres;
    n->data.where_construct.elsewhere_body = elsewhere_body;
    return n;
}

AstNode *ast_elsewhere_block(AstNode *mask, AstNode *body) {
    AstNode *n = alloc_node(AST_ELSEWHERE_BLOCK);
    n->data.else_if_block.cond = mask;
    n->data.else_if_block.body = body;
    return n;
}

AstNode *ast_goto_stmt(int label) {
    AstNode *n = alloc_node(AST_GOTO_STMT);
    n->data.goto_stmt.label = label;
    return n;
}

AstNode *ast_computed_goto(AstList *labels, AstNode *expr) {
    AstNode *n = alloc_node(AST_COMPUTED_GOTO);
    n->data.computed_goto.labels = labels;
    n->data.computed_goto.expr = expr;
    return n;
}

AstNode *ast_goto_assigned(const char *var, AstList *labels) {
    AstNode *n = alloc_node(AST_ASSIGNED_GOTO);
    n->data.assigned_goto.var = dup_str(var);
    n->data.assigned_goto.labels = labels;
    return n;
}

AstNode *ast_io_stmt(AstKind kind, AstList *controls, AstList *items) {
    AstNode *n = alloc_node(kind);
    n->data.io_stmt.controls = controls;
    n->data.io_stmt.items = items;
    return n;
}

AstNode *ast_print_stmt(AstNode *format, AstList *items) {
    AstNode *n = alloc_node(AST_PRINT_STMT);
    n->data.print_stmt.format = format;
    n->data.print_stmt.items = items;
    return n;
}

AstNode *ast_io_control(const char *keyword, AstNode *value) {
    AstNode *n = alloc_node(AST_IO_CONTROL);
    n->data.io_control.keyword = dup_str(keyword);
    n->data.io_control.value = value;
    return n;
}

AstNode *ast_io_implied_do(AstList *items, const char *var,
                           AstNode *start, AstNode *end, AstNode *stride) {
    AstNode *n = alloc_node(AST_IO_IMPLIED_DO);
    n->data.implied_do.items = items;
    n->data.implied_do.var = dup_str(var);
    n->data.implied_do.start = start;
    n->data.implied_do.end = end;
    n->data.implied_do.stride = stride;
    return n;
}

AstNode *ast_allocate_stmt(AstList *objects, AstNode *stat) {
    AstNode *n = alloc_node(AST_ALLOCATE_STMT);
    n->data.alloc_stmt.objects = objects;
    n->data.alloc_stmt.stat = stat;
    return n;
}

AstNode *ast_deallocate_stmt(AstList *objects, AstNode *stat) {
    AstNode *n = alloc_node(AST_DEALLOCATE_STMT);
    n->data.alloc_stmt.objects = objects;
    n->data.alloc_stmt.stat = stat;
    return n;
}

AstNode *ast_nullify_stmt(AstList *objects) {
    AstNode *n = alloc_node(AST_NULLIFY_STMT);
    n->data.alloc_stmt.objects = objects;
    return n;
}

AstNode *ast_labeled_stmt(int label, AstNode *stmt) {
    AstNode *n = alloc_node(AST_LABELED_STMT);
    n->data.labeled.label = label;
    n->data.labeled.stmt = stmt;
    return n;
}

AstNode *ast_stmt_list(AstList *stmts) {
    AstNode *n = alloc_node(AST_STMT_LIST);
    n->data.list.stmts = stmts;
    return n;
}

AstNode *ast_spec_part(AstList *stmts) {
    AstNode *n = alloc_node(AST_SPEC_PART);
    n->data.list.stmts = stmts;
    return n;
}

AstNode *ast_exec_part(AstList *stmts) {
    AstNode *n = alloc_node(AST_EXEC_PART);
    n->data.list.stmts = stmts;
    return n;
}

AstNode *ast_translation_unit(AstList *units) {
    AstNode *n = alloc_node(AST_TRANSLATION_UNIT);
    n->data.list.stmts = units;
    return n;
}

/* ========== Memory Cleanup ========== */

void ast_free(AstNode *node) {
    if (!node)
        return;

    switch (node->kind) {
    case AST_INT:
    case AST_REAL:
    case AST_COMPLEX:
    case AST_LOGICAL:
    case AST_IMPLICIT_NONE:
    case AST_CONTINUE_STMT:
    case AST_GOTO_STMT:
        break;
    case AST_STRING:
    case AST_INCLUDE_STMT:
        free(node->data.str_val);
        break;
    case AST_BOZ:
        free(node->data.boz.digits);
        break;
    case AST_NAME:
        free(node->data.name.id);
        break;
    case AST_DESIGNATOR:
        ast_free(node->data.designator.base);
        ast_list_free(node->data.designator.subscripts);
        break;
    case AST_MEMBER_ACCESS:
        ast_free(node->data.member.object);
        free(node->data.member.component);
        break;
    case AST_SUBSTRING:
        ast_free(node->data.substring.base);
        ast_free(node->data.substring.start);
        ast_free(node->data.substring.end);
        break;
    case AST_BINOP:
        free(node->data.binop.defined_op);
        ast_free(node->data.binop.left);
        ast_free(node->data.binop.right);
        break;
    case AST_UNARYOP:
        free(node->data.unaryop.defined_op);
        ast_free(node->data.unaryop.operand);
        break;
    case AST_PAREN_EXPR:
        ast_free(node->data.paren.expr);
        break;
    case AST_ARRAY_CONSTRUCTOR:
        ast_list_free(node->data.array_ctor.values);
        break;
    case AST_IMPLIED_DO:
    case AST_IO_IMPLIED_DO:
        ast_list_free(node->data.implied_do.items);
        free(node->data.implied_do.var);
        ast_free(node->data.implied_do.start);
        ast_free(node->data.implied_do.end);
        ast_free(node->data.implied_do.stride);
        break;
    case AST_ACTUAL_ARG:
        free(node->data.actual_arg.keyword);
        ast_free(node->data.actual_arg.expr);
        break;
    case AST_SECTION_SUBSCRIPT:
        ast_free(node->data.section.lower);
        ast_free(node->data.section.upper);
        ast_free(node->data.section.stride);
        break;
    case AST_INTRINSIC_TYPE:
        ast_free(node->data.intrinsic_type.kind_selector);
        ast_free(node->data.intrinsic_type.char_selector);
        break;
    case AST_DERIVED_TYPE_SPEC:
        free(node->data.derived_type_spec.name);
        break;
    case AST_KIND_SELECTOR:
        ast_free(node->data.kind_selector.kind_expr);
        break;
    case AST_CHAR_SELECTOR:
        ast_free(node->data.char_selector.len_expr);
        ast_free(node->data.char_selector.kind_expr);
        break;
    case AST_TYPE_DECL:
    case AST_COMPONENT_DEF:
        ast_free(node->data.type_decl.type_spec);
        ast_list_free(node->data.type_decl.attrs);
        ast_list_free(node->data.type_decl.entities);
        break;
    case AST_ATTR_SPEC:
        ast_free(node->data.attr_spec.detail);
        break;
    case AST_ENTITY_DECL:
        free(node->data.entity_decl.name);
        ast_free(node->data.entity_decl.array_spec);
        ast_free(node->data.entity_decl.char_len);
        ast_free(node->data.entity_decl.init);
        break;
    case AST_ARRAY_SPEC:
        ast_list_free(node->data.array_spec.bounds);
        break;
    case AST_DATA_SET:
        ast_list_free(node->data.data_set.objects);
        ast_list_free(node->data.data_set.values);
        break;
    case AST_DERIVED_TYPE_DEF:
        free(node->data.derived_type_def.name);
        ast_list_free(node->data.derived_type_def.components);
        break;
    case AST_INTERFACE_BLOCK:
        ast_free(node->data.interface_block.generic_spec);
        ast_list_free(node->data.interface_block.specs);
        break;
    case AST_GENERIC_SPEC:
        free(node->data.generic_spec.name);
        break;
    case AST_PROGRAM:
        free(node->data.program.name);
        ast_free(node->data.program.spec_part);
        ast_free(node->data.program.exec_part);
        ast_list_free(node->data.program.contains);
        break;
    case AST_MODULE:
        free(node->data.module.name);
        ast_free(node->data.module.spec_part);
        ast_list_free(node->data.module.contains);
        break;
    case AST_SUBROUTINE:
        free(node->data.subroutine.name);
        ast_list_free(node->data.subroutine.args);
        ast_free(node->data.subroutine.spec_part);
        ast_free(node->data.subroutine.exec_part);
        ast_list_free(node->data.subroutine.contains);
        break;
    case AST_FUNCTION:
        free(node->data.function.name);
        ast_list_free(node->data.function.args);
        ast_free(node->data.function.result_type);
        free(node->data.function.result_name);
        ast_free(node->data.function.spec_part);
        ast_free(node->data.function.exec_part);
        ast_list_free(node->data.function.contains);
        break;
    case AST_BLOCK_DATA:
        free(node->data.block_data.name);
        ast_free(node->data.block_data.spec_part);
        break;
    case AST_CONTAINS:
        ast_list_free(node->data.contains.subprograms);
        break;
    case AST_USE_STMT:
        free(node->data.use_stmt.module_name);
        ast_list_free(node->data.use_stmt.items);
        break;
    case AST_RENAME:
        free(node->data.rename.local_name);
        free(node->data.rename.use_name);
        break;
    case AST_IMPLICIT_STMT:
        ast_free(node->data.implicit_stmt.type_spec);
        ast_list_free(node->data.implicit_stmt.letter_specs);
        break;
    case AST_FORMAT_STMT:
        free(node->data.format_stmt.spec);
        break;
    case AST_ENTRY_STMT:
        free(node->data.entry_stmt.name);
        ast_list_free(node->data.entry_stmt.args);
        free(node->data.entry_stmt.result);
        break;
    case AST_COMMON_BLOCK:
        free(node->data.common_block.name);
        ast_list_free(node->data.common_block.objects);
        break;
    case AST_ACCESS_STMT:
        ast_list_free(node->data.access_stmt.names);
        break;
    case AST_ASSIGNMENT:
    case AST_POINTER_ASSIGNMENT:
        ast_free(node->data.assign.lhs);
        ast_free(node->data.assign.rhs);
        break;
    case AST_CALL_STMT:
        free(node->data.call_stmt.name);
        ast_list_free(node->data.call_stmt.args);
        break;
    case AST_RETURN_STMT:
    case AST_STOP_STMT:
    case AST_PAUSE_STMT:
    case AST_DO_WHILE:
        ast_free(node->data.expr_stmt.expr);
        break;
    case AST_CYCLE_STMT:
    case AST_EXIT_STMT:
        free(node->data.name_stmt.name);
        break;
    case AST_IF_STMT:
    case AST_WHERE_STMT:
        ast_free(node->data.if_stmt.cond);
        ast_free(node->data.if_stmt.stmt);
        break;
    case AST_IF_CONSTRUCT:
        free(node->data.if_construct.name);
        ast_free(node->data.if_construct.cond);
        ast_free(node->data.if_construct.then_part);
        ast_list_free(node->data.if_construct.else_ifs);
        ast_free(node->data.if_construct.else_part);
        break;
    case AST_ELSE_IF_BLOCK:
    case AST_ELSEWHERE_BLOCK:
        ast_free(node->data.else_if_block.cond);
        ast_free(node->data.else_if_block.body);
        break;
    case AST_ARITHMETIC_IF:
        ast_free(node->data.arith_if.expr);
        break;
    case AST_DO_CONSTRUCT:
        free(node->data.do_construct.name);
        ast_free(node->data.do_construct.control);
        ast_free(node->data.do_construct.body);
        break;
    case AST_DO_CONTROL:
        free(node->data.do_control.var);
        ast_free(node->data.do_control.start);
        ast_free(node->data.do_control.end);
        ast_free(node->data.do_control.stride);
        break;
    case AST_SELECT_CASE:
        free(node->data.select_case.name);
        ast_free(node->data.select_case.expr);
        ast_list_free(node->data.select_case.cases);
        break;
    case AST_CASE_BLOCK:
        ast_free(node->data.case_block.selector);
        ast_free(node->data.case_block.body);
        break;
    case AST_CASE_SELECTOR:
        ast_list_free(node->data.case_selector.values);
        break;
    case AST_WHERE_CONSTRUCT:
        ast_free(node->data.where_construct.mask);
        ast_free(node->data.where_construct.body);
        ast_list_free(node->data.where_construct.masked_elsewheres);
        ast_free(node->data.where_construct.elsewhere_body);
        break;
    case AST_COMPUTED_GOTO:
        ast_list_free(node->data.computed_goto.labels);
        ast_free(node->data.computed_goto.expr);
        break;
    case AST_ASSIGNED_GOTO:
        free(node->data.assigned_goto.var);
        ast_list_free(node->data.assigned_goto.labels);
        break;
    case AST_READ_STMT:
    case AST_WRITE_STMT:
    case AST_OPEN_STMT:
    case AST_CLOSE_STMT:
    case AST_INQUIRE_STMT:
    case AST_BACKSPACE_STMT:
    case AST_REWIND_STMT:
    case AST_ENDFILE_STMT:
        ast_list_free(node->data.io_stmt.controls);
        ast_list_free(node->data.io_stmt.items);
        break;
    case AST_PRINT_STMT:
        ast_free(node->data.print_stmt.format);
        ast_list_free(node->data.print_stmt.items);
        break;
    case AST_IO_CONTROL:
        free(node->data.io_control.keyword);
        ast_free(node->data.io_control.value);
        break;
    case AST_ALLOCATE_STMT:
    case AST_DEALLOCATE_STMT:
    case AST_NULLIFY_STMT:
        ast_list_free(node->data.alloc_stmt.objects);
        ast_free(node->data.alloc_stmt.stat);
        break;
    case AST_LABELED_STMT:
        ast_free(node->data.labeled.stmt);
        break;
    case AST_PROCEDURE_STMT:
    case AST_PARAMETER_STMT:
    case AST_COMMON_STMT:
    case AST_EQUIVALENCE_STMT:
    case AST_DATA_STMT:
    case AST_SAVE_STMT:
    case AST_EXTERNAL_STMT:
    case AST_INTRINSIC_STMT:
    case AST_NAMELIST_STMT:
    case AST_STMT_LIST:
    case AST_SPEC_PART:
    case AST_EXEC_PART:
    case AST_TRANSLATION_UNIT:
        ast_list_free(node->data.list.stmts);
        break;
    }

    free(node);
}

/* ========== Name Tables ========== */

const char *ast_kind_name(AstKind kind) {
    switch (kind) {
    case AST_INT:               return "INT";
    case AST_REAL:              return "REAL";
    case AST_COMPLEX:           return "COMPLEX";
    case AST_LOGICAL:           return "LOGICAL";
    case AST_STRING:            return "STRING";
    case AST_BOZ:               return "BOZ";
    case AST_NAME:              return "NAME";
    case AST_DESIGNATOR:        return "DESIGNATOR";
    case AST_MEMBER_ACCESS:     return "MEMBER_ACCESS";
    case AST_SUBSTRING:         return "SUBSTRING";
    case AST_BINOP:             return "BINOP";
    case AST_UNARYOP:           return "UNARYOP";
    case AST_PAREN_EXPR:        return "PAREN_EXPR";
    case AST_ARRAY_CONSTRUCTOR: return "ARRAY_CONSTRUCTOR";
    case AST_IMPLIED_DO:        return "IMPLIED_DO";
    case AST_ACTUAL_ARG:        return "ACTUAL_ARG";
    case AST_SECTION_SUBSCRIPT: return "SECTION_SUBSCRIPT";
    case AST_INTRINSIC_TYPE:    return "INTRINSIC_TYPE";
    case AST_DERIVED_TYPE_SPEC: return "DERIVED_TYPE_SPEC";
    case AST_KIND_SELECTOR:     return "KIND_SELECTOR";
    case AST_CHAR_SELECTOR:     return "CHAR_SELECTOR";
    case AST_TYPE_DECL:         return "TYPE_DECL";
    case AST_ATTR_SPEC:         return "ATTR_SPEC";
    case AST_ENTITY_DECL:       return "ENTITY_DECL";
    case AST_ARRAY_SPEC:        return "ARRAY_SPEC";
    case AST_DATA_SET:          return "DATA_SET";
    case AST_DERIVED_TYPE_DEF:  return "DERIVED_TYPE_DEF";
    case AST_COMPONENT_DEF:     return "COMPONENT_DEF";
    case AST_INTERFACE_BLOCK:   return "INTERFACE_BLOCK";
    case AST_GENERIC_SPEC:      return "GENERIC_SPEC";
    case AST_PROCEDURE_STMT:    return "PROCEDURE_STMT";
    case AST_PROGRAM:           return "PROGRAM";
    case AST_MODULE:            return "MODULE";
    case AST_SUBROUTINE:        return "SUBROUTINE";
    case AST_FUNCTION:          return "FUNCTION";
    case AST_BLOCK_DATA:        return "BLOCK_DATA";
    case AST_CONTAINS:          return "CONTAINS";
    case AST_USE_STMT:          return "USE_STMT";
    case AST_RENAME:            return "RENAME";
    case AST_IMPLICIT_STMT:     return "IMPLICIT_STMT";
    case AST_IMPLICIT_NONE:     return "IMPLICIT_NONE";
    case AST_PARAMETER_STMT:    return "PARAMETER_STMT";
    case AST_FORMAT_STMT:       return "FORMAT_STMT";
    case AST_INCLUDE_STMT:      return "INCLUDE_STMT";
    case AST_ENTRY_STMT:        return "ENTRY_STMT";
    case AST_COMMON_STMT:       return "COMMON_STMT";
    case AST_COMMON_BLOCK:      return "COMMON_BLOCK";
    case AST_EQUIVALENCE_STMT:  return "EQUIVALENCE_STMT";
    case AST_DATA_STMT:         return "DATA_STMT";
    case AST_SAVE_STMT:         return "SAVE_STMT";
    case AST_EXTERNAL_STMT:     return "EXTERNAL_STMT";
    case AST_INTRINSIC_STMT:    return "INTRINSIC_STMT";
    case AST_NAMELIST_STMT:     return "NAMELIST_STMT";
    case AST_ACCESS_STMT:       return "ACCESS_STMT";
    case AST_ASSIGNMENT:        return "ASSIGNMENT";
    case AST_POINTER_ASSIGNMENT:return "POINTER_ASSIGNMENT";
    case AST_CALL_STMT:         return "CALL_STMT";
    case AST_RETURN_STMT:       return "RETURN_STMT";
    case AST_STOP_STMT:         return "STOP_STMT";
    case AST_PAUSE_STMT:        return "PAUSE_STMT";
    case AST_CONTINUE_STMT:     return "CONTINUE_STMT";
    case AST_CYCLE_STMT:        return "CYCLE_STMT";
    case AST_EXIT_STMT:         return "EXIT_STMT";
    case AST_IF_STMT:           return "IF_STMT";
    case AST_IF_CONSTRUCT:      return "IF_CONSTRUCT";
    case AST_ELSE_IF_BLOCK:     return "ELSE_IF_BLOCK";
    case AST_ARITHMETIC_IF:     return "ARITHMETIC_IF";
    case AST_DO_CONSTRUCT:      return "DO_CONSTRUCT";
    case AST_DO_WHILE:          return "DO_WHILE";
    case AST_DO_CONTROL:        return "DO_CONTROL";
    case AST_SELECT_CASE:       return "SELECT_CASE";
    case AST_CASE_BLOCK:        return "CASE_BLOCK";
    case AST_CASE_SELECTOR:     return "CASE_SELECTOR";
    case AST_WHERE_STMT:        return "WHERE_STMT";
    case AST_WHERE_CONSTRUCT:   return "WHERE_CONSTRUCT";
    case AST_ELSEWHERE_BLOCK:   return "ELSEWHERE_BLOCK";
    case AST_GOTO_STMT:         return "GOTO_STMT";
    case AST_COMPUTED_GOTO:     return "COMPUTED_GOTO";
    case AST_ASSIGNED_GOTO:     return "ASSIGNED_GOTO";
    case AST_READ_STMT:         return "READ_STMT";
    case AST_WRITE_STMT:        return "WRITE_STMT";
    case AST_PRINT_STMT:        return "PRINT_STMT";
    case AST_OPEN_STMT:         return "OPEN_STMT";
    case AST_CLOSE_STMT:        return "CLOSE_STMT";
    case AST_INQUIRE_STMT:      return "INQUIRE_STMT";
    case AST_BACKSPACE_STMT:    return "BACKSPACE_STMT";
    case AST_REWIND_STMT:       return "REWIND_STMT";
    case AST_ENDFILE_STMT:      return "ENDFILE_STMT";
    case AST_IO_CONTROL:        return "IO_CONTROL";
    case AST_IO_IMPLIED_DO:     return "IO_IMPLIED_DO";
    case AST_ALLOCATE_STMT:     return "ALLOCATE_STMT";
    case AST_DEALLOCATE_STMT:   return "DEALLOCATE_STMT";
    case AST_NULLIFY_STMT:      return "NULLIFY_STMT";
    case AST_LABELED_STMT:      return "LABELED_STMT";
    case AST_STMT_LIST:         return "STMT_LIST";
    case AST_SPEC_PART:         return "SPEC_PART";
    case AST_EXEC_PART:         return "EXEC_PART";
    case AST_TRANSLATION_UNIT:  return "TRANSLATION_UNIT";
    }
    return "UNKNOWN";
}

const char *op_name(Operator op) {
    switch (op) {
    case FOP_ADD:     return "+";
    case FOP_SUB:     return "-";
    case FOP_MUL:     return "*";
    case FOP_DIV:     return "/";
    case FOP_POWER:   return "**";
    case FOP_NEG:     return "-";
    case FOP_POS:     return "+";
    case FOP_EQ:      return "==";
    case FOP_NE:      return "/=";
    case FOP_LT:      return "<";
    case FOP_LE:      return "<=";
    case FOP_GT:      return ">";
    case FOP_GE:      return ">=";
    case FOP_AND:     return ".AND.";
    case FOP_OR:      return ".OR.";
    case FOP_NOT:     return ".NOT.";
    case FOP_EQV:     return ".EQV.";
    case FOP_NEQV:    return ".NEQV.";
    case FOP_CONCAT:  return "//";
    case FOP_DEFINED: return ".defined.";
    }
    return "?";
}

static const char *intrinsic_type_name(IntrinsicTypeKind k) {
    switch (k) {
    case TYPE_INTEGER:   return "INTEGER";
    case TYPE_REAL:      return "REAL";
    case TYPE_DOUBLE:    return "DOUBLE PRECISION";
    case TYPE_COMPLEX:   return "COMPLEX";
    case TYPE_CHARACTER: return "CHARACTER";
    case TYPE_LOGICAL:   return "LOGICAL";
    }
    return "?";
}

static const char *attr_name(AttributeKind a) {
    switch (a) {
    case ATTR_PARAMETER:    return "PARAMETER";
    case ATTR_ALLOCATABLE:  return "ALLOCATABLE";
    case ATTR_POINTER:      return "POINTER";
    case ATTR_TARGET:       return "TARGET";
    case ATTR_SAVE:         return "SAVE";
    case ATTR_INTENT_IN:    return "INTENT(IN)";
    case ATTR_INTENT_OUT:   return "INTENT(OUT)";
    case ATTR_INTENT_INOUT: return "INTENT(INOUT)";
    case ATTR_OPTIONAL:     return "OPTIONAL";
    case ATTR_DIMENSION:    return "DIMENSION";
    case ATTR_EXTERNAL:     return "EXTERNAL";
    case ATTR_INTRINSIC:    return "INTRINSIC";
    case ATTR_PRIVATE:      return "PRIVATE";
    case ATTR_PUBLIC:       return "PUBLIC";
    case ATTR_RECURSIVE:    return "RECURSIVE";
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
        printf(": %lld\n", node->data.int_val);
        break;
    case AST_REAL:
        printf(": %g\n", node->data.real_val);
        break;
    case AST_COMPLEX:
        printf(": (%g, %g)\n",
               node->data.complex_val.re, node->data.complex_val.im);
        break;
    case AST_LOGICAL:
        printf(": %s\n", node->data.logical_val ? ".TRUE." : ".FALSE.");
        break;
    case AST_STRING:
    case AST_INCLUDE_STMT:
        printf(": '%s'\n", node->data.str_val ? node->data.str_val : "");
        break;
    case AST_BOZ:
        printf(": %c'%s'\n", node->data.boz.base,
               node->data.boz.digits ? node->data.boz.digits : "");
        break;
    case AST_NAME:
        printf(": %s\n", node->data.name.id ? node->data.name.id : "");
        break;
    case AST_DESIGNATOR:
        printf("\n");
        ast_print(node->data.designator.base, indent + 1);
        print_list(node->data.designator.subscripts, indent + 1);
        break;
    case AST_MEMBER_ACCESS:
        printf(": %%%s\n",
               node->data.member.component ? node->data.member.component : "");
        ast_print(node->data.member.object, indent + 1);
        break;
    case AST_SUBSTRING:
        printf("\n");
        ast_print(node->data.substring.base, indent + 1);
        if (node->data.substring.start) {
            print_indent(indent + 1); printf("start:\n");
            ast_print(node->data.substring.start, indent + 2);
        }
        if (node->data.substring.end) {
            print_indent(indent + 1); printf("end:\n");
            ast_print(node->data.substring.end, indent + 2);
        }
        break;
    case AST_BINOP:
        printf(": %s\n",
               node->data.binop.defined_op ?
               node->data.binop.defined_op : op_name(node->data.binop.op));
        ast_print(node->data.binop.left, indent + 1);
        ast_print(node->data.binop.right, indent + 1);
        break;
    case AST_UNARYOP:
        printf(": %s\n",
               node->data.unaryop.defined_op ?
               node->data.unaryop.defined_op : op_name(node->data.unaryop.op));
        ast_print(node->data.unaryop.operand, indent + 1);
        break;
    case AST_PAREN_EXPR:
        printf("\n");
        ast_print(node->data.paren.expr, indent + 1);
        break;
    case AST_ARRAY_CONSTRUCTOR:
        printf("\n");
        print_list(node->data.array_ctor.values, indent + 1);
        break;
    case AST_IMPLIED_DO:
    case AST_IO_IMPLIED_DO:
        printf(": %s\n",
               node->data.implied_do.var ? node->data.implied_do.var : "");
        print_list(node->data.implied_do.items, indent + 1);
        ast_print(node->data.implied_do.start, indent + 1);
        ast_print(node->data.implied_do.end, indent + 1);
        if (node->data.implied_do.stride)
            ast_print(node->data.implied_do.stride, indent + 1);
        break;
    case AST_ACTUAL_ARG:
        if (node->data.actual_arg.keyword)
            printf(": %s=\n", node->data.actual_arg.keyword);
        else
            printf("\n");
        ast_print(node->data.actual_arg.expr, indent + 1);
        break;
    case AST_SECTION_SUBSCRIPT:
        printf("\n");
        if (node->data.section.lower) {
            print_indent(indent + 1); printf("lower:\n");
            ast_print(node->data.section.lower, indent + 2);
        }
        if (node->data.section.upper) {
            print_indent(indent + 1); printf("upper:\n");
            ast_print(node->data.section.upper, indent + 2);
        }
        if (node->data.section.stride) {
            print_indent(indent + 1); printf("stride:\n");
            ast_print(node->data.section.stride, indent + 2);
        }
        break;
    case AST_INTRINSIC_TYPE:
        printf(": %s\n",
               intrinsic_type_name(node->data.intrinsic_type.type_kind));
        ast_print(node->data.intrinsic_type.kind_selector, indent + 1);
        ast_print(node->data.intrinsic_type.char_selector, indent + 1);
        break;
    case AST_DERIVED_TYPE_SPEC:
        printf(": %s\n",
               node->data.derived_type_spec.name ?
               node->data.derived_type_spec.name : "");
        break;
    case AST_KIND_SELECTOR:
        printf("\n");
        ast_print(node->data.kind_selector.kind_expr, indent + 1);
        break;
    case AST_CHAR_SELECTOR:
        printf("\n");
        if (node->data.char_selector.len_expr) {
            print_indent(indent + 1); printf("len:\n");
            ast_print(node->data.char_selector.len_expr, indent + 2);
        }
        if (node->data.char_selector.kind_expr) {
            print_indent(indent + 1); printf("kind:\n");
            ast_print(node->data.char_selector.kind_expr, indent + 2);
        }
        break;
    case AST_TYPE_DECL:
    case AST_COMPONENT_DEF:
        printf("\n");
        ast_print(node->data.type_decl.type_spec, indent + 1);
        print_list(node->data.type_decl.attrs, indent + 1);
        print_list(node->data.type_decl.entities, indent + 1);
        break;
    case AST_ATTR_SPEC:
        printf(": %s\n", attr_name(node->data.attr_spec.attr));
        ast_print(node->data.attr_spec.detail, indent + 1);
        break;
    case AST_ENTITY_DECL:
        printf(": %s\n",
               node->data.entity_decl.name ? node->data.entity_decl.name : "");
        ast_print(node->data.entity_decl.array_spec, indent + 1);
        ast_print(node->data.entity_decl.char_len, indent + 1);
        if (node->data.entity_decl.init) {
            print_indent(indent + 1); printf("init:\n");
            ast_print(node->data.entity_decl.init, indent + 2);
        }
        break;
    case AST_ARRAY_SPEC:
        printf("\n");
        print_list(node->data.array_spec.bounds, indent + 1);
        break;
    case AST_DATA_SET:
        printf("\n");
        print_indent(indent + 1); printf("objects:\n");
        print_list(node->data.data_set.objects, indent + 2);
        print_indent(indent + 1); printf("values:\n");
        print_list(node->data.data_set.values, indent + 2);
        break;
    case AST_DERIVED_TYPE_DEF:
        printf(": %s\n",
               node->data.derived_type_def.name ?
               node->data.derived_type_def.name : "");
        print_list(node->data.derived_type_def.components, indent + 1);
        break;
    case AST_INTERFACE_BLOCK:
        printf("\n");
        ast_print(node->data.interface_block.generic_spec, indent + 1);
        print_list(node->data.interface_block.specs, indent + 1);
        break;
    case AST_GENERIC_SPEC:
        printf(": %s\n",
               node->data.generic_spec.name ?
               node->data.generic_spec.name : "ASSIGNMENT(=)");
        break;
    case AST_PROGRAM:
        printf(": %s\n",
               node->data.program.name ? node->data.program.name : "(anonymous)");
        ast_print(node->data.program.spec_part, indent + 1);
        ast_print(node->data.program.exec_part, indent + 1);
        if (node->data.program.contains) {
            print_indent(indent + 1); printf("contains:\n");
            print_list(node->data.program.contains, indent + 2);
        }
        break;
    case AST_MODULE:
        printf(": %s\n",
               node->data.module.name ? node->data.module.name : "");
        ast_print(node->data.module.spec_part, indent + 1);
        if (node->data.module.contains) {
            print_indent(indent + 1); printf("contains:\n");
            print_list(node->data.module.contains, indent + 2);
        }
        break;
    case AST_SUBROUTINE:
        printf(": %s%s\n",
               node->data.subroutine.is_recursive ? "RECURSIVE " : "",
               node->data.subroutine.name ? node->data.subroutine.name : "");
        if (node->data.subroutine.args) {
            print_indent(indent + 1); printf("args:\n");
            print_list(node->data.subroutine.args, indent + 2);
        }
        ast_print(node->data.subroutine.spec_part, indent + 1);
        ast_print(node->data.subroutine.exec_part, indent + 1);
        if (node->data.subroutine.contains) {
            print_indent(indent + 1); printf("contains:\n");
            print_list(node->data.subroutine.contains, indent + 2);
        }
        break;
    case AST_FUNCTION:
        printf(": %s%s",
               node->data.function.is_recursive ? "RECURSIVE " : "",
               node->data.function.name ? node->data.function.name : "");
        if (node->data.function.result_name)
            printf(" RESULT(%s)", node->data.function.result_name);
        printf("\n");
        ast_print(node->data.function.result_type, indent + 1);
        if (node->data.function.args) {
            print_indent(indent + 1); printf("args:\n");
            print_list(node->data.function.args, indent + 2);
        }
        ast_print(node->data.function.spec_part, indent + 1);
        ast_print(node->data.function.exec_part, indent + 1);
        if (node->data.function.contains) {
            print_indent(indent + 1); printf("contains:\n");
            print_list(node->data.function.contains, indent + 2);
        }
        break;
    case AST_BLOCK_DATA:
        printf(": %s\n",
               node->data.block_data.name ?
               node->data.block_data.name : "(anonymous)");
        ast_print(node->data.block_data.spec_part, indent + 1);
        break;
    case AST_CONTAINS:
        printf("\n");
        print_list(node->data.contains.subprograms, indent + 1);
        break;
    case AST_USE_STMT:
        printf(": %s%s\n",
               node->data.use_stmt.module_name ?
               node->data.use_stmt.module_name : "",
               node->data.use_stmt.is_only ? " (ONLY)" : "");
        print_list(node->data.use_stmt.items, indent + 1);
        break;
    case AST_RENAME:
        printf(": %s => %s\n",
               node->data.rename.local_name ? node->data.rename.local_name : "",
               node->data.rename.use_name ? node->data.rename.use_name : "");
        break;
    case AST_IMPLICIT_STMT:
        printf("\n");
        ast_print(node->data.implicit_stmt.type_spec, indent + 1);
        print_list(node->data.implicit_stmt.letter_specs, indent + 1);
        break;
    case AST_IMPLICIT_NONE:
    case AST_CONTINUE_STMT:
        printf("\n");
        break;
    case AST_FORMAT_STMT:
        printf(": %d %s\n", node->data.format_stmt.label,
               node->data.format_stmt.spec ? node->data.format_stmt.spec : "");
        break;
    case AST_ENTRY_STMT:
        printf(": %s\n",
               node->data.entry_stmt.name ? node->data.entry_stmt.name : "");
        print_list(node->data.entry_stmt.args, indent + 1);
        break;
    case AST_COMMON_BLOCK:
        printf(": /%s/\n",
               node->data.common_block.name ? node->data.common_block.name : "");
        print_list(node->data.common_block.objects, indent + 1);
        break;
    case AST_ACCESS_STMT:
        printf(": %s\n", node->data.access_stmt.is_public ? "PUBLIC" : "PRIVATE");
        print_list(node->data.access_stmt.names, indent + 1);
        break;
    case AST_ASSIGNMENT:
    case AST_POINTER_ASSIGNMENT:
        printf("\n");
        ast_print(node->data.assign.lhs, indent + 1);
        ast_print(node->data.assign.rhs, indent + 1);
        break;
    case AST_CALL_STMT:
        printf(": %s\n",
               node->data.call_stmt.name ? node->data.call_stmt.name : "");
        print_list(node->data.call_stmt.args, indent + 1);
        break;
    case AST_RETURN_STMT:
    case AST_STOP_STMT:
    case AST_PAUSE_STMT:
    case AST_DO_WHILE:
        printf("\n");
        ast_print(node->data.expr_stmt.expr, indent + 1);
        break;
    case AST_CYCLE_STMT:
    case AST_EXIT_STMT:
        if (node->data.name_stmt.name)
            printf(": %s\n", node->data.name_stmt.name);
        else
            printf("\n");
        break;
    case AST_IF_STMT:
    case AST_WHERE_STMT:
        printf("\n");
        ast_print(node->data.if_stmt.cond, indent + 1);
        ast_print(node->data.if_stmt.stmt, indent + 1);
        break;
    case AST_IF_CONSTRUCT:
        if (node->data.if_construct.name)
            printf(": %s\n", node->data.if_construct.name);
        else
            printf("\n");
        print_indent(indent + 1); printf("cond:\n");
        ast_print(node->data.if_construct.cond, indent + 2);
        print_indent(indent + 1); printf("then:\n");
        ast_print(node->data.if_construct.then_part, indent + 2);
        print_list(node->data.if_construct.else_ifs, indent + 1);
        if (node->data.if_construct.else_part) {
            print_indent(indent + 1); printf("else:\n");
            ast_print(node->data.if_construct.else_part, indent + 2);
        }
        break;
    case AST_ELSE_IF_BLOCK:
    case AST_ELSEWHERE_BLOCK:
        printf("\n");
        ast_print(node->data.else_if_block.cond, indent + 1);
        ast_print(node->data.else_if_block.body, indent + 1);
        break;
    case AST_ARITHMETIC_IF:
        printf(": (%d, %d, %d)\n",
               node->data.arith_if.label_neg,
               node->data.arith_if.label_zero,
               node->data.arith_if.label_pos);
        ast_print(node->data.arith_if.expr, indent + 1);
        break;
    case AST_DO_CONSTRUCT:
        if (node->data.do_construct.name)
            printf(": %s\n", node->data.do_construct.name);
        else
            printf("\n");
        ast_print(node->data.do_construct.control, indent + 1);
        ast_print(node->data.do_construct.body, indent + 1);
        break;
    case AST_DO_CONTROL:
        printf(": %s\n",
               node->data.do_control.var ? node->data.do_control.var : "");
        ast_print(node->data.do_control.start, indent + 1);
        ast_print(node->data.do_control.end, indent + 1);
        ast_print(node->data.do_control.stride, indent + 1);
        break;
    case AST_SELECT_CASE:
        if (node->data.select_case.name)
            printf(": %s\n", node->data.select_case.name);
        else
            printf("\n");
        ast_print(node->data.select_case.expr, indent + 1);
        print_list(node->data.select_case.cases, indent + 1);
        break;
    case AST_CASE_BLOCK:
        printf("\n");
        ast_print(node->data.case_block.selector, indent + 1);
        ast_print(node->data.case_block.body, indent + 1);
        break;
    case AST_CASE_SELECTOR:
        printf("%s\n", node->data.case_selector.is_default ? ": DEFAULT" : "");
        print_list(node->data.case_selector.values, indent + 1);
        break;
    case AST_WHERE_CONSTRUCT:
        printf("\n");
        ast_print(node->data.where_construct.mask, indent + 1);
        ast_print(node->data.where_construct.body, indent + 1);
        print_list(node->data.where_construct.masked_elsewheres, indent + 1);
        ast_print(node->data.where_construct.elsewhere_body, indent + 1);
        break;
    case AST_GOTO_STMT:
        printf(": %d\n", node->data.goto_stmt.label);
        break;
    case AST_COMPUTED_GOTO:
        printf("\n");
        print_list(node->data.computed_goto.labels, indent + 1);
        ast_print(node->data.computed_goto.expr, indent + 1);
        break;
    case AST_ASSIGNED_GOTO:
        printf(": %s\n",
               node->data.assigned_goto.var ? node->data.assigned_goto.var : "");
        print_list(node->data.assigned_goto.labels, indent + 1);
        break;
    case AST_READ_STMT:
    case AST_WRITE_STMT:
    case AST_OPEN_STMT:
    case AST_CLOSE_STMT:
    case AST_INQUIRE_STMT:
    case AST_BACKSPACE_STMT:
    case AST_REWIND_STMT:
    case AST_ENDFILE_STMT:
        printf("\n");
        if (node->data.io_stmt.controls) {
            print_indent(indent + 1); printf("controls:\n");
            print_list(node->data.io_stmt.controls, indent + 2);
        }
        if (node->data.io_stmt.items) {
            print_indent(indent + 1); printf("items:\n");
            print_list(node->data.io_stmt.items, indent + 2);
        }
        break;
    case AST_PRINT_STMT:
        printf("\n");
        if (node->data.print_stmt.format) {
            print_indent(indent + 1); printf("format:\n");
            ast_print(node->data.print_stmt.format, indent + 2);
        }
        print_list(node->data.print_stmt.items, indent + 1);
        break;
    case AST_IO_CONTROL:
        if (node->data.io_control.keyword)
            printf(": %s=\n", node->data.io_control.keyword);
        else
            printf("\n");
        ast_print(node->data.io_control.value, indent + 1);
        break;
    case AST_ALLOCATE_STMT:
    case AST_DEALLOCATE_STMT:
    case AST_NULLIFY_STMT:
        printf("\n");
        print_list(node->data.alloc_stmt.objects, indent + 1);
        if (node->data.alloc_stmt.stat) {
            print_indent(indent + 1); printf("stat:\n");
            ast_print(node->data.alloc_stmt.stat, indent + 2);
        }
        break;
    case AST_LABELED_STMT:
        printf(": %d\n", node->data.labeled.label);
        ast_print(node->data.labeled.stmt, indent + 1);
        break;
    case AST_PROCEDURE_STMT:
    case AST_PARAMETER_STMT:
    case AST_COMMON_STMT:
    case AST_EQUIVALENCE_STMT:
    case AST_DATA_STMT:
    case AST_SAVE_STMT:
    case AST_EXTERNAL_STMT:
    case AST_INTRINSIC_STMT:
    case AST_NAMELIST_STMT:
    case AST_STMT_LIST:
    case AST_SPEC_PART:
    case AST_EXEC_PART:
    case AST_TRANSLATION_UNIT:
        printf("\n");
        print_list(node->data.list.stmts, indent + 1);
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
        fprintf(out, ": %lld", node->data.int_val);
        break;
    case AST_REAL:
        fprintf(out, ": %g", node->data.real_val);
        break;
    case AST_COMPLEX:
        fprintf(out, ": (%g,%g)",
                node->data.complex_val.re, node->data.complex_val.im);
        break;
    case AST_NAME:
        fputs(": ", out);
        dot_escape(out, node->data.name.id);
        break;
    case AST_BINOP:
        fputs(": ", out);
        dot_escape(out, node->data.binop.defined_op ?
                   node->data.binop.defined_op : op_name(node->data.binop.op));
        break;
    case AST_UNARYOP:
        fputs(": ", out);
        dot_escape(out, node->data.unaryop.defined_op ?
                   node->data.unaryop.defined_op :
                   op_name(node->data.unaryop.op));
        break;
    case AST_PROGRAM:
        if (node->data.program.name) {
            fputs(": ", out);
            dot_escape(out, node->data.program.name);
        }
        break;
    case AST_MODULE:
        fputs(": ", out);
        dot_escape(out, node->data.module.name);
        break;
    case AST_SUBROUTINE:
        fputs(": ", out);
        dot_escape(out, node->data.subroutine.name);
        break;
    case AST_FUNCTION:
        fputs(": ", out);
        dot_escape(out, node->data.function.name);
        break;
    case AST_ENTITY_DECL:
        fputs(": ", out);
        dot_escape(out, node->data.entity_decl.name);
        break;
    default:
        break;
    }
    fputs("\"];\n", out);

    switch (node->kind) {
    case AST_DESIGNATOR:
        dot_edge(out, id, node->data.designator.base, "base", next_id);
        dot_edge_list(out, id, node->data.designator.subscripts, "sub", next_id);
        break;
    case AST_MEMBER_ACCESS:
        dot_edge(out, id, node->data.member.object, NULL, next_id);
        break;
    case AST_SUBSTRING:
        dot_edge(out, id, node->data.substring.base, "base", next_id);
        dot_edge(out, id, node->data.substring.start, "lo", next_id);
        dot_edge(out, id, node->data.substring.end, "hi", next_id);
        break;
    case AST_BINOP:
        dot_edge(out, id, node->data.binop.left, "L", next_id);
        dot_edge(out, id, node->data.binop.right, "R", next_id);
        break;
    case AST_UNARYOP:
        dot_edge(out, id, node->data.unaryop.operand, NULL, next_id);
        break;
    case AST_PAREN_EXPR:
        dot_edge(out, id, node->data.paren.expr, NULL, next_id);
        break;
    case AST_ARRAY_CONSTRUCTOR:
        dot_edge_list(out, id, node->data.array_ctor.values, NULL, next_id);
        break;
    case AST_TYPE_DECL:
    case AST_COMPONENT_DEF:
        dot_edge(out, id, node->data.type_decl.type_spec, "type", next_id);
        dot_edge_list(out, id, node->data.type_decl.attrs, "attr", next_id);
        dot_edge_list(out, id, node->data.type_decl.entities, "ent", next_id);
        break;
    case AST_ENTITY_DECL:
        dot_edge(out, id, node->data.entity_decl.init, "init", next_id);
        break;
    case AST_PROGRAM:
        dot_edge(out, id, node->data.program.spec_part, "spec", next_id);
        dot_edge(out, id, node->data.program.exec_part, "exec", next_id);
        dot_edge_list(out, id, node->data.program.contains, "sub", next_id);
        break;
    case AST_MODULE:
        dot_edge(out, id, node->data.module.spec_part, "spec", next_id);
        dot_edge_list(out, id, node->data.module.contains, "sub", next_id);
        break;
    case AST_SUBROUTINE:
        dot_edge(out, id, node->data.subroutine.spec_part, "spec", next_id);
        dot_edge(out, id, node->data.subroutine.exec_part, "exec", next_id);
        dot_edge_list(out, id, node->data.subroutine.contains, "sub", next_id);
        break;
    case AST_FUNCTION:
        dot_edge(out, id, node->data.function.spec_part, "spec", next_id);
        dot_edge(out, id, node->data.function.exec_part, "exec", next_id);
        dot_edge_list(out, id, node->data.function.contains, "sub", next_id);
        break;
    case AST_ASSIGNMENT:
    case AST_POINTER_ASSIGNMENT:
        dot_edge(out, id, node->data.assign.lhs, "lhs", next_id);
        dot_edge(out, id, node->data.assign.rhs, "rhs", next_id);
        break;
    case AST_IF_STMT:
    case AST_WHERE_STMT:
        dot_edge(out, id, node->data.if_stmt.cond, "cond", next_id);
        dot_edge(out, id, node->data.if_stmt.stmt, "stmt", next_id);
        break;
    case AST_IF_CONSTRUCT:
        dot_edge(out, id, node->data.if_construct.cond, "cond", next_id);
        dot_edge(out, id, node->data.if_construct.then_part, "then", next_id);
        dot_edge_list(out, id, node->data.if_construct.else_ifs, "elif", next_id);
        dot_edge(out, id, node->data.if_construct.else_part, "else", next_id);
        break;
    case AST_DO_CONSTRUCT:
        dot_edge(out, id, node->data.do_construct.control, "ctrl", next_id);
        dot_edge(out, id, node->data.do_construct.body, "body", next_id);
        break;
    case AST_SELECT_CASE:
        dot_edge(out, id, node->data.select_case.expr, "expr", next_id);
        dot_edge_list(out, id, node->data.select_case.cases, "case", next_id);
        break;
    case AST_CASE_BLOCK:
        dot_edge(out, id, node->data.case_block.selector, "sel", next_id);
        dot_edge(out, id, node->data.case_block.body, "body", next_id);
        break;
    case AST_LABELED_STMT:
        dot_edge(out, id, node->data.labeled.stmt, NULL, next_id);
        break;
    case AST_STMT_LIST:
    case AST_SPEC_PART:
    case AST_EXEC_PART:
    case AST_TRANSLATION_UNIT:
        dot_edge_list(out, id, node->data.list.stmts, NULL, next_id);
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
