/*
 * ast.c - Fortran 90 AST Implementation
 *
 * Provides AST node constructors and utility functions.
 */

#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include "ast.h"

/* ========== Helper Functions ========== */

static AstNode *alloc_node(AstKind kind) {
    AstNode *n = (AstNode *)calloc(1, sizeof(AstNode));
    n->kind = kind;
    n->lineno = yylineno;
    return n;
}

static char *dup_str(const char *s) {
    return s ? strdup(s) : NULL;
}

/* ========== List Functions ========== */

AstList *ast_list_new(void) {
    AstList *list = (AstList *)calloc(1, sizeof(AstList));
    return list;
}

void ast_list_append(AstList *list, AstNode *node) {
    if (!list) return;
    if (list->count >= list->capacity) {
        int new_cap = list->capacity ? list->capacity * 2 : 4;
        list->items = (AstNode **)realloc(list->items, new_cap * sizeof(AstNode *));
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
    AstList *list = ast_list_new();
    ast_list_append(list, node);
    return list;
}

/* ========== Literal Constructors ========== */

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
    n->data.logical_val = value;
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

/* ========== Name/Designator Constructors ========== */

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

AstNode *ast_substring(AstNode *parent, AstNode *start, AstNode *end) {
    AstNode *n = alloc_node(AST_SUBSTRING);
    n->data.substring.parent = parent;
    n->data.substring.start = start;
    n->data.substring.end = end;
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

AstNode *ast_paren_expr(AstNode *expr) {
    AstNode *n = alloc_node(AST_PAREN_EXPR);
    n->data.unaryop.operand = expr;
    return n;
}

AstNode *ast_array_constructor(AstList *elements) {
    AstNode *n = alloc_node(AST_ARRAY_CONSTRUCTOR);
    n->data.array_ctor.elements = elements;
    return n;
}

AstNode *ast_implied_do(AstList *exprs, const char *var,
                        AstNode *start, AstNode *end, AstNode *stride) {
    AstNode *n = alloc_node(AST_IMPLIED_DO);
    n->data.implied_do.exprs = exprs;
    n->data.implied_do.var = dup_str(var);
    n->data.implied_do.start = start;
    n->data.implied_do.end = end;
    n->data.implied_do.stride = stride;
    return n;
}

AstNode *ast_section_subscript(AstNode *lower, AstNode *upper, AstNode *stride) {
    AstNode *n = alloc_node(AST_SECTION_SUBSCRIPT);
    n->data.section.lower = lower;
    n->data.section.upper = upper;
    n->data.section.stride = stride;
    return n;
}

AstNode *ast_actual_arg(const char *keyword, AstNode *expr) {
    AstNode *n = alloc_node(AST_ACTUAL_ARG);
    n->data.actual_arg.keyword = dup_str(keyword);
    n->data.actual_arg.expr = expr;
    return n;
}

/* ========== Program Unit Constructors ========== */

AstNode *ast_program(const char *name, AstNode *spec, AstNode *exec, AstList *internal) {
    AstNode *n = alloc_node(AST_PROGRAM);
    n->data.program.name = dup_str(name);
    n->data.program.spec_part = spec;
    n->data.program.exec_part = exec;
    n->data.program.internal = internal;
    return n;
}

AstNode *ast_module(const char *name, AstNode *spec, AstList *subprograms) {
    AstNode *n = alloc_node(AST_MODULE);
    n->data.module.name = dup_str(name);
    n->data.module.spec_part = spec;
    n->data.module.subprograms = subprograms;
    return n;
}

AstNode *ast_subroutine(const char *name, AstList *args, AstNode *spec,
                        AstNode *exec, AstList *internal) {
    AstNode *n = alloc_node(AST_SUBROUTINE);
    n->data.subroutine.name = dup_str(name);
    n->data.subroutine.args = args;
    n->data.subroutine.spec_part = spec;
    n->data.subroutine.exec_part = exec;
    n->data.subroutine.internal = internal;
    return n;
}

AstNode *ast_function(const char *name, AstList *args, const char *result,
                      AstNode *type, AstNode *spec, AstNode *exec, AstList *internal) {
    AstNode *n = alloc_node(AST_FUNCTION);
    n->data.function.name = dup_str(name);
    n->data.function.args = args;
    n->data.function.result_name = dup_str(result);
    n->data.function.type_spec = type;
    n->data.function.spec_part = spec;
    n->data.function.exec_part = exec;
    n->data.function.internal = internal;
    return n;
}

AstNode *ast_block_data(const char *name, AstNode *spec) {
    AstNode *n = alloc_node(AST_BLOCK_DATA);
    n->data.block_data.name = dup_str(name);
    n->data.block_data.spec_part = spec;
    return n;
}

AstNode *ast_contains(AstList *subprograms) {
    AstNode *n = alloc_node(AST_CONTAINS);
    n->data.contains.subprograms = subprograms;
    return n;
}

/* End statement kinds */
enum {
    END_PROGRAM = 1,
    END_MODULE,
    END_SUBROUTINE,
    END_FUNCTION,
    END_BLOCK_DATA,
    END_IF,
    END_DO,
    END_SELECT,
    END_WHERE,
    END_FORALL,
    END_TYPE,
    END_INTERFACE
};

AstNode *ast_end_stmt(int end_kind, const char *name) {
    AstNode *n = alloc_node(AST_END_STMT);
    n->data.end_stmt.end_kind = end_kind;
    n->data.end_stmt.name = dup_str(name);
    return n;
}

/* ========== Specification Constructors ========== */

AstNode *ast_spec_part(AstList *stmts) {
    AstNode *n = alloc_node(AST_SPEC_PART);
    n->data.stmt_list.stmts = stmts;
    return n;
}

AstNode *ast_exec_part(AstList *stmts) {
    AstNode *n = alloc_node(AST_EXEC_PART);
    n->data.stmt_list.stmts = stmts;
    return n;
}

AstNode *ast_stmt_list(AstList *stmts) {
    AstNode *n = alloc_node(AST_STMT_LIST);
    n->data.stmt_list.stmts = stmts;
    return n;
}

AstNode *ast_implicit_none(void) {
    AstNode *n = alloc_node(AST_IMPLICIT_NONE);
    return n;
}

AstNode *ast_parameter_stmt(AstList *params) {
    AstNode *n = alloc_node(AST_PARAMETER_STMT);
    n->data.stmt_list.stmts = params;
    return n;
}

/* ========== Type Declaration Constructors ========== */

AstNode *ast_intrinsic_type(IntrinsicTypeKind kind, AstNode *kind_sel, AstNode *char_sel) {
    AstNode *n = alloc_node(AST_INTRINSIC_TYPE);
    n->data.intrinsic_type.type_kind = kind;
    n->data.intrinsic_type.kind_sel = kind_sel;
    n->data.intrinsic_type.char_len = char_sel;
    return n;
}

AstNode *ast_kind_selector(AstNode *expr) {
    AstNode *n = alloc_node(AST_KIND_SELECTOR);
    n->data.kind_selector.expr = expr;
    return n;
}

AstNode *ast_char_selector(AstNode *len, AstNode *kind) {
    AstNode *n = alloc_node(AST_CHAR_SELECTOR);
    n->data.char_selector.len = len;
    n->data.char_selector.kind = kind;
    return n;
}

AstNode *ast_type_decl(AstNode *type_spec, AstList *attrs, AstList *entities) {
    AstNode *n = alloc_node(AST_TYPE_DECL);
    n->data.type_decl.type_spec = type_spec;
    n->data.type_decl.attrs = attrs;
    n->data.type_decl.entities = entities;
    return n;
}

AstNode *ast_attr_spec(AttributeKind kind, AstNode *value) {
    AstNode *n = alloc_node(AST_ATTR_SPEC);
    n->data.attr_spec.attr_kind = kind;
    n->data.attr_spec.value = value;
    return n;
}

AstNode *ast_entity_decl(const char *name, AstNode *array_spec, AstNode *char_len, AstNode *init) {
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

/* ========== Executable Statement Constructors ========== */

AstNode *ast_assignment(AstNode *lhs, AstNode *rhs) {
    AstNode *n = alloc_node(AST_ASSIGNMENT);
    n->data.assignment.lhs = lhs;
    n->data.assignment.rhs = rhs;
    return n;
}

AstNode *ast_if_stmt(AstNode *cond, AstNode *then_stmt) {
    AstNode *n = alloc_node(AST_IF_STMT);
    n->data.if_stmt.condition = cond;
    n->data.if_stmt.then_stmt = then_stmt;
    return n;
}

AstNode *ast_if_construct(const char *name, AstNode *cond, AstNode *then_block,
                          AstList *else_if_blocks, AstNode *else_block) {
    AstNode *n = alloc_node(AST_IF_CONSTRUCT);
    n->data.if_construct.construct_name = dup_str(name);
    n->data.if_construct.condition = cond;
    n->data.if_construct.then_block = then_block;
    n->data.if_construct.else_if_blocks = else_if_blocks;
    n->data.if_construct.else_block = else_block;
    return n;
}

AstNode *ast_else_if_block(AstNode *cond, AstNode *block) {
    AstNode *n = alloc_node(AST_ELSE_IF_BLOCK);
    n->data.else_if_block.condition = cond;
    n->data.else_if_block.block = block;
    return n;
}

AstNode *ast_do_construct(const char *name, AstNode *control, AstNode *block) {
    AstNode *n = alloc_node(AST_DO_CONSTRUCT);
    n->data.do_construct.construct_name = dup_str(name);
    n->data.do_construct.control = control;
    n->data.do_construct.block = block;
    n->data.do_construct.terminal_label = 0;
    return n;
}

AstNode *ast_do_control(const char *var, AstNode *start, AstNode *end, AstNode *stride) {
    AstNode *n = alloc_node(AST_DO_CONTROL);
    n->data.do_control.var = dup_str(var);
    n->data.do_control.start = start;
    n->data.do_control.end = end;
    n->data.do_control.stride = stride;
    return n;
}

AstNode *ast_do_while(AstNode *cond) {
    AstNode *n = alloc_node(AST_DO_WHILE);
    n->data.do_while.construct_name = NULL;
    n->data.do_while.condition = cond;
    n->data.do_while.block = NULL;
    return n;
}

AstNode *ast_print_stmt(AstNode *format, AstList *items) {
    AstNode *n = alloc_node(AST_PRINT_STMT);
    n->data.io_stmt.controls = items;  /* Reuse io_stmt structure */
    n->data.io_stmt.items = NULL;
    return n;
}

AstNode *ast_call_stmt(const char *name, AstList *args) {
    AstNode *n = alloc_node(AST_CALL_STMT);
    n->data.call_stmt.name = dup_str(name);
    n->data.call_stmt.args = args;
    return n;
}

AstNode *ast_continue_stmt(void) {
    return alloc_node(AST_CONTINUE_STMT);
}

AstNode *ast_cycle_stmt(const char *name) {
    AstNode *n = alloc_node(AST_CYCLE_STMT);
    n->data.cycle_exit.construct_name = dup_str(name);
    return n;
}

AstNode *ast_exit_stmt(const char *name) {
    AstNode *n = alloc_node(AST_EXIT_STMT);
    n->data.cycle_exit.construct_name = dup_str(name);
    return n;
}

AstNode *ast_return_stmt(AstNode *expr) {
    AstNode *n = alloc_node(AST_RETURN_STMT);
    n->data.return_stmt.expr = expr;
    return n;
}

AstNode *ast_stop_stmt(AstNode *code) {
    AstNode *n = alloc_node(AST_STOP_STMT);
    n->data.stop_stmt.code = code;
    return n;
}

/* ========== USE statement ========== */

AstNode *ast_use_stmt(const char *module_name, bool only, AstList *renames) {
    AstNode *n = alloc_node(AST_USE_STMT);
    n->data.use_stmt.module_name = dup_str(module_name);
    n->data.use_stmt.only = only;
    n->data.use_stmt.renames = renames;
    return n;
}

AstNode *ast_rename(const char *local_name, const char *use_name) {
    AstNode *n = alloc_node(AST_RENAME);
    n->data.rename.local_name = dup_str(local_name);
    n->data.rename.use_name = dup_str(use_name);
    return n;
}

/* ========== INTERFACE block ========== */

AstNode *ast_interface_block(AstNode *generic_spec, AstList *specs) {
    AstNode *n = alloc_node(AST_INTERFACE_BLOCK);
    /* Store in stmt_list for simplicity */
    n->data.stmt_list.stmts = specs;
    return n;
}

AstNode *ast_generic_spec(GenericKind kind, const char *operator_name) {
    AstNode *n = alloc_node(AST_GENERIC_SPEC);
    n->data.generic_spec.kind = kind;
    n->data.generic_spec.operator_name = operator_name ? dup_str(operator_name) : NULL;
    return n;
}

AstNode *ast_procedure_stmt(AstList *names) {
    AstNode *n = alloc_node(AST_PROCEDURE_STMT);
    n->data.stmt_list.stmts = names;
    return n;
}

/* ========== I/O Statements ========== */

AstNode *ast_io_stmt(AstKind kind, AstList *controls, AstList *items) {
    AstNode *n = alloc_node(kind);
    n->data.io_stmt.controls = controls;
    n->data.io_stmt.items = items;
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
    n->data.implied_do.exprs = items;
    n->data.implied_do.var = dup_str(var);
    n->data.implied_do.start = start;
    n->data.implied_do.end = end;
    n->data.implied_do.stride = stride;
    return n;
}

/* ========== SELECT CASE ========== */

AstNode *ast_select_case(const char *name, AstNode *selector, AstList *cases) {
    AstNode *n = alloc_node(AST_SELECT_CASE);
    n->data.select_case.construct_name = dup_str(name);
    n->data.select_case.selector = selector;
    n->data.select_case.cases = cases;
    return n;
}

AstNode *ast_case_block(AstNode *selector, AstNode *block) {
    AstNode *n = alloc_node(AST_CASE_BLOCK);
    n->data.case_block.selector = selector;
    n->data.case_block.block = block;
    return n;
}

AstNode *ast_case_selector(bool is_default, AstList *ranges) {
    AstNode *n = alloc_node(AST_CASE_SELECTOR);
    n->data.case_selector.is_default = is_default;
    n->data.case_selector.ranges = ranges;
    return n;
}

/* ========== WHERE ========== */

AstNode *ast_where_construct(AstNode *cond, AstNode *body, AstList *elsewhere, AstNode *default_else) {
    AstNode *n = alloc_node(AST_WHERE_CONSTRUCT);
    n->data.if_construct.condition = cond;
    n->data.if_construct.then_block = body;
    n->data.if_construct.else_if_blocks = elsewhere;
    n->data.if_construct.else_block = default_else;
    return n;
}

AstNode *ast_where_stmt(AstNode *cond, AstNode *stmt) {
    AstNode *n = alloc_node(AST_WHERE_STMT);
    n->data.if_stmt.condition = cond;
    n->data.if_stmt.then_stmt = stmt;
    return n;
}

AstNode *ast_elsewhere_block(AstNode *cond, AstNode *block) {
    AstNode *n = alloc_node(AST_ELSEWHERE_BLOCK);
    n->data.else_if_block.condition = cond;
    n->data.else_if_block.block = block;
    return n;
}

/* ========== FORALL ========== */

AstNode *ast_forall_construct(AstList *triplets, AstNode *mask, AstNode *body) {
    AstNode *n = alloc_node(AST_FORALL_CONSTRUCT);
    n->data.stmt_list.stmts = triplets;
    /* Use do_while structure to store mask and body */
    return n;
}

AstNode *ast_forall_stmt(AstList *triplets, AstNode *mask, AstNode *stmt) {
    AstNode *n = alloc_node(AST_FORALL_STMT);
    n->data.stmt_list.stmts = triplets;
    return n;
}

AstNode *ast_forall_triplet(const char *var, AstNode *start, AstNode *end, AstNode *stride) {
    AstNode *n = alloc_node(AST_FORALL_TRIPLET);
    n->data.do_control.var = dup_str(var);
    n->data.do_control.start = start;
    n->data.do_control.end = end;
    n->data.do_control.stride = stride;
    return n;
}

/* ========== GOTO ========== */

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
    n->data.computed_goto.labels = labels;
    n->data.computed_goto.expr = ast_name(var);  /* store var name as expr */
    return n;
}

AstNode *ast_arithmetic_if(AstNode *expr, int label1, int label2, int label3) {
    /* Store as computed goto with three labels */
    AstNode *n = alloc_node(AST_IF_STMT);
    n->data.if_stmt.condition = expr;
    return n;
}

AstNode *ast_pause_stmt(AstNode *code) {
    AstNode *n = alloc_node(AST_PAUSE_STMT);
    n->data.stop_stmt.code = code;
    return n;
}

/* ========== Labeled Statement ========== */

AstNode *ast_labeled_stmt(int label, AstNode *stmt) {
    AstNode *n = alloc_node(AST_LABELED_STMT);
    n->data.labeled_stmt.label = label;
    n->data.labeled_stmt.stmt = stmt;
    return n;
}

/* ========== Specification Statements ========== */

AstNode *ast_data_stmt(AstList *sets) {
    AstNode *n = alloc_node(AST_DATA_STMT);
    n->data.stmt_list.stmts = sets;
    return n;
}

AstNode *ast_common_stmt(AstList *blocks) {
    AstNode *n = alloc_node(AST_COMMON_STMT);
    n->data.stmt_list.stmts = blocks;
    return n;
}

AstNode *ast_common_block(const char *name, AstList *objects) {
    AstNode *n = alloc_node(AST_COMMON_BLOCK);
    n->data.name.id = dup_str(name);
    return n;
}

AstNode *ast_equivalence_stmt(AstList *sets) {
    AstNode *n = alloc_node(AST_EQUIVALENCE_STMT);
    n->data.stmt_list.stmts = sets;
    return n;
}

AstNode *ast_namelist_stmt(AstList *groups) {
    AstNode *n = alloc_node(AST_NAMELIST_STMT);
    n->data.stmt_list.stmts = groups;
    return n;
}

AstNode *ast_save_stmt(AstList *names) {
    AstNode *n = alloc_node(AST_SAVE_STMT);
    n->data.stmt_list.stmts = names;
    return n;
}

AstNode *ast_external_stmt(AstList *names) {
    AstNode *n = alloc_node(AST_EXTERNAL_STMT);
    n->data.stmt_list.stmts = names;
    return n;
}

AstNode *ast_intrinsic_stmt(AstList *names) {
    AstNode *n = alloc_node(AST_INTRINSIC_STMT);
    n->data.stmt_list.stmts = names;
    return n;
}

AstNode *ast_implicit_stmt(AstNode *type_spec, AstList *letter_specs) {
    AstNode *n = alloc_node(AST_IMPLICIT_STMT);
    n->data.implicit_stmt.type_spec = type_spec;
    n->data.implicit_stmt.letter_specs = letter_specs;
    return n;
}

AstNode *ast_format_stmt(int label, const char *format_str) {
    AstNode *n = alloc_node(AST_FORMAT_STMT);
    n->data.format_stmt.label = label;
    n->data.format_stmt.format_spec = format_str ? dup_str(format_str) : NULL;
    return n;
}

AstNode *ast_include_stmt(const char *filename) {
    AstNode *n = alloc_node(AST_INCLUDE_STMT);
    n->data.include_stmt.filename = filename ? dup_str(filename) : NULL;
    return n;
}

/* ========== Derived Types ========== */

AstNode *ast_derived_type_def(const char *name, AstList *components) {
    AstNode *n = alloc_node(AST_DERIVED_TYPE_DEF);
    n->data.name.id = dup_str(name);
    return n;
}

AstNode *ast_derived_type_spec(const char *type_name) {
    AstNode *n = alloc_node(AST_DERIVED_TYPE_SPEC);
    n->data.derived_type.type_name = dup_str(type_name);
    return n;
}

AstNode *ast_component_def(AstNode *type_spec, AstList *attrs, AstList *decls) {
    AstNode *n = alloc_node(AST_COMPONENT_DEF);
    n->data.type_decl.type_spec = type_spec;
    n->data.type_decl.attrs = attrs;
    n->data.type_decl.entities = decls;
    return n;
}

/* ========== Allocation ========== */

AstNode *ast_allocate_stmt(AstList *allocs, AstNode *stat) {
    AstNode *n = alloc_node(AST_ALLOCATE_STMT);
    n->data.io_stmt.controls = allocs;
    n->data.io_stmt.items = stat ? ast_list_single(stat) : NULL;
    return n;
}

AstNode *ast_deallocate_stmt(AstList *names, AstNode *stat) {
    AstNode *n = alloc_node(AST_DEALLOCATE_STMT);
    n->data.io_stmt.controls = names;
    n->data.io_stmt.items = stat ? ast_list_single(stat) : NULL;
    return n;
}

AstNode *ast_nullify_stmt(AstList *names) {
    AstNode *n = alloc_node(AST_NULLIFY_STMT);
    n->data.stmt_list.stmts = names;
    return n;
}

AstNode *ast_pointer_assignment(AstNode *pointer, AstNode *target) {
    AstNode *n = alloc_node(AST_POINTER_ASSIGNMENT);
    n->data.ptr_assign.pointer = pointer;
    n->data.ptr_assign.target = target;
    return n;
}

/* ========== ENTRY ========== */

AstNode *ast_entry_stmt(const char *name, AstList *args, const char *result) {
    AstNode *n = alloc_node(AST_ENTRY_STMT);
    n->data.subroutine.name = dup_str(name);
    n->data.subroutine.args = args;
    return n;
}

/* ========== Access Statements ========== */

AstNode *ast_access_stmt(bool is_public, AstList *names) {
    AstNode *n = alloc_node(AST_ATTR_SPEC);
    n->data.attr_spec.attr_kind = is_public ? ATTR_PUBLIC : ATTR_PRIVATE;
    return n;
}

/* ========== Top Level ========== */

AstNode *ast_translation_unit(AstList *units) {
    AstNode *n = alloc_node(AST_TRANSLATION_UNIT);
    n->data.trans_unit.units = units;
    return n;
}

/* ========== Debug Functions ========== */

const char *ast_kind_name(AstKind kind) {
    static const char *names[] = {
        "INT", "REAL", "COMPLEX", "LOGICAL", "STRING", "BOZ",
        "NAME", "DESIGNATOR", "MEMBER_ACCESS", "SUBSTRING",
        "BINOP", "UNARYOP", "PAREN_EXPR", "ARRAY_CONSTRUCTOR",
        "IMPLIED_DO", "ACTUAL_ARG", "SECTION_SUBSCRIPT",
        "INTRINSIC_TYPE", "DERIVED_TYPE_SPEC", "KIND_SELECTOR", "CHAR_SELECTOR",
        "TYPE_DECL", "ATTR_SPEC", "ENTITY_DECL", "ARRAY_SPEC", "DIMENSION_BOUND",
        "DERIVED_TYPE_DEF", "COMPONENT_DEF",
        "INTERFACE_BLOCK", "GENERIC_SPEC", "PROCEDURE_STMT",
        "PROGRAM", "MODULE", "SUBROUTINE", "FUNCTION", "BLOCK_DATA", "CONTAINS",
        "USE_STMT", "RENAME", "IMPLICIT_STMT", "IMPLICIT_NONE",
        "PARAMETER_STMT", "FORMAT_STMT", "ENTRY_STMT",
        "COMMON_STMT", "COMMON_BLOCK", "EQUIVALENCE_STMT", "DATA_STMT",
        "SAVE_STMT", "EXTERNAL_STMT", "INTRINSIC_STMT", "NAMELIST_STMT",
        "ASSIGNMENT", "POINTER_ASSIGNMENT", "CALL_STMT",
        "RETURN_STMT", "STOP_STMT", "PAUSE_STMT", "CONTINUE_STMT",
        "CYCLE_STMT", "EXIT_STMT",
        "IF_STMT", "IF_CONSTRUCT", "ELSE_IF_BLOCK", "ELSE_BLOCK",
        "DO_CONSTRUCT", "DO_WHILE", "DO_CONTROL",
        "SELECT_CASE", "CASE_BLOCK", "CASE_SELECTOR",
        "WHERE_STMT", "WHERE_CONSTRUCT", "ELSEWHERE_BLOCK",
        "FORALL_STMT", "FORALL_CONSTRUCT", "FORALL_TRIPLET",
        "GOTO_STMT", "COMPUTED_GOTO", "ASSIGNED_GOTO",
        "READ_STMT", "WRITE_STMT", "PRINT_STMT",
        "OPEN_STMT", "CLOSE_STMT", "INQUIRE_STMT",
        "BACKSPACE_STMT", "REWIND_STMT", "ENDFILE_STMT",
        "IO_CONTROL", "IO_IMPLIED_DO",
        "ALLOCATE_STMT", "DEALLOCATE_STMT", "NULLIFY_STMT",
        "LABELED_STMT", "STMT_LIST", "SPEC_PART", "EXEC_PART", "END_STMT",
        "TRANSLATION_UNIT"
    };
    if (kind >= 0 && kind < sizeof(names)/sizeof(names[0])) {
        return names[kind];
    }
    return "UNKNOWN";
}

const char *op_name(Operator op) {
    static const char *names[] = {
        "+", "-", "*", "/", "**", "neg", "pos",
        ".EQ.", ".NE.", ".LT.", ".LE.", ".GT.", ".GE.",
        ".AND.", ".OR.", ".NOT.", ".EQV.", ".NEQV.",
        "//", ".defined."
    };
    if (op >= 0 && op < sizeof(names)/sizeof(names[0])) {
        return names[op];
    }
    return "?";
}

static void print_indent(int indent) {
    for (int i = 0; i < indent; i++) {
        printf("  ");
    }
}

void ast_print(AstNode *node, int indent) {
    if (!node) {
        print_indent(indent);
        printf("(null)\n");
        return;
    }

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
        printf(": (%g, %g)\n", node->data.complex_val.re, node->data.complex_val.im);
        break;

    case AST_LOGICAL:
        printf(": %s\n", node->data.logical_val ? ".TRUE." : ".FALSE.");
        break;

    case AST_STRING:
        printf(": '%s'\n", node->data.str_val ? node->data.str_val : "");
        break;

    case AST_NAME:
        printf(": %s\n", node->data.name.id ? node->data.name.id : "");
        break;

    case AST_PROGRAM:
        printf(": %s\n", node->data.program.name ? node->data.program.name : "(unnamed)");
        if (node->data.program.spec_part) {
            ast_print(node->data.program.spec_part, indent + 1);
        }
        if (node->data.program.exec_part) {
            ast_print(node->data.program.exec_part, indent + 1);
        }
        if (node->data.program.internal) {
            print_indent(indent + 1);
            printf("INTERNAL:\n");
            for (int i = 0; i < node->data.program.internal->count; i++) {
                ast_print(node->data.program.internal->items[i], indent + 2);
            }
        }
        break;

    case AST_SPEC_PART:
    case AST_EXEC_PART:
    case AST_STMT_LIST:
        printf("\n");
        if (node->data.stmt_list.stmts) {
            for (int i = 0; i < node->data.stmt_list.stmts->count; i++) {
                ast_print(node->data.stmt_list.stmts->items[i], indent + 1);
            }
        }
        break;

    case AST_TRANSLATION_UNIT:
        printf("\n");
        if (node->data.trans_unit.units) {
            for (int i = 0; i < node->data.trans_unit.units->count; i++) {
                ast_print(node->data.trans_unit.units->items[i], indent + 1);
            }
        }
        break;

    case AST_IMPLICIT_NONE:
        printf("\n");
        break;

    case AST_END_STMT:
        printf(": kind=%d name=%s\n",
               node->data.end_stmt.end_kind,
               node->data.end_stmt.name ? node->data.end_stmt.name : "(none)");
        break;

    default:
        printf("\n");
        break;
    }
}
