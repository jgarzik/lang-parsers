/*
 * c99.y - Portable POSIX yacc grammar for ISO/IEC 9899:1999 (C99)
 *
 * Follows ISO/IEC 9899:1999 Annex A (Language syntax summary) and the
 * classical Jeff Lee / Jutta Degener ANSI/ISO C grammar lineage.
 *
 * Key LALR(1) techniques demonstrated for study:
 *   1. Typedef-name lexer feedback ("the lexer hack", C99 6.7.7):
 *      declaration_specifiers is split into builtin-type and unique-type
 *      (struct/union/enum/typedef-name) paths so typedef names can be
 *      redeclared/shadowed in inner scopes with zero conflicts.
 *   2. Dangling-else resolution (C99 6.8.4.1):
 *      Resolved explicitly with %nonassoc LOWER_THAN_ELSE / KW_ELSE
 *      (the sole precedence directive in the grammar; all expression
 *      precedence is encoded directly in the stratified grammar rules).
 *
 * Conflicts: 0 shift/reduce, 0 reduce/reduce.
 */

%{
#include <stdbool.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include "ast.h"

extern int yylex(void);
extern int lex_lineno;
extern int lex_col;
extern const char *lex_filename;

void yyerror(const char *s);

AstNode *parsed_ast = NULL;
int parse_errors = 0;

/* Register declared identifiers into the scoped typedef symbol table. */
static void register_declaration(AstList *specs, AstList *decls) {
    bool is_td = ast_specs_has_typedef(specs);
    if (!decls)
        return;
    for (int i = 0; i < decls->count; i++) {
        const char *name = ast_declarator_name(decls->items[i]);
        if (name)
            symtab_add(name, is_td);
    }
}

/* Register function parameter names as non-typedefs in the body scope. */
static void register_func_params(const AstNode *decl) {
    while (decl) {
        if (decl->kind == AST_POINTER) {
            decl = decl->data.pointer.pointee;
        } else if (decl->kind == AST_FUNC_DECL) {
            AstList *params = decl->data.func_decl.params;
            if (params) {
                for (int i = 0; i < params->count; i++) {
                    AstNode *p = params->items[i];
                    if (p && p->kind == AST_PARAM && p->data.param.declarator) {
                        const char *name =
                            ast_declarator_name(p->data.param.declarator);
                        if (name)
                            symtab_add(name, false);
                    } else if (p && p->kind == AST_NAME) {
                        symtab_add(p->data.name.id, false);
                    }
                }
            }
            return;
        } else {
            return;
        }
    }
}

static bool params_are_variadic(const AstList *params) {
    if (!params || params->count == 0)
        return false;
    AstNode *last = params->items[params->count - 1];
    return last && last->kind == AST_ELLIPSIS_PARAM;
}

static AstNode *attach_pointer(AstNode *ptr, AstNode *target) {
    AstNode *p = ptr;
    while (p->data.pointer.pointee != NULL)
        p = p->data.pointer.pointee;
    p->data.pointer.pointee = target;
    return ptr;
}
%}

/* ========== Semantic Value Union ========== */

%union {
    unsigned long long uval;
    double dval;
    int cval;
    char *sval;
    AstNode *node;
    AstList *list;
    Operator op;
    int quals;
}

/* ========== Tokens (C99 6.4) ========== */

%token <sval> IDENTIFIER
%token <sval> TYPEDEF_NAME
%token <uval> INTEGER_CONSTANT
%token <dval> FLOAT_CONSTANT
%token <cval> CHAR_CONSTANT
%token <sval> STRING_LITERAL
%token LEX_ERROR

/* Keywords (C99 6.4.1) */
%token KW_AUTO KW_BREAK KW_CASE KW_CHAR KW_CONST KW_CONTINUE KW_DEFAULT
%token KW_DO KW_DOUBLE KW_ELSE KW_ENUM KW_EXTERN KW_FLOAT KW_FOR KW_GOTO
%token KW_IF KW_INLINE KW_INT KW_LONG KW_REGISTER KW_RESTRICT KW_RETURN
%token KW_SHORT KW_SIGNED KW_SIZEOF KW_STATIC KW_STRUCT KW_SWITCH
%token KW_TYPEDEF KW_UNION KW_UNSIGNED KW_VOID KW_VOLATILE KW_WHILE
%token KW_BOOL KW_COMPLEX KW_IMAGINARY

/* Multi-character punctuators (C99 6.4.6) */
%token ELLIPSIS
%token LEFT_ASSIGN RIGHT_ASSIGN ADD_ASSIGN SUB_ASSIGN MUL_ASSIGN
%token DIV_ASSIGN MOD_ASSIGN AND_ASSIGN XOR_ASSIGN OR_ASSIGN
%token LEFT_OP RIGHT_OP LE_OP GE_OP EQ_OP NE_OP
%token AND_OP OR_OP INC_OP DEC_OP PTR_OP

/*
 * Canonical dangling-else resolution (C99 6.8.4.1):
 * Shift KW_ELSE onto the innermost unmatched 'if' rather than reducing.
 */
%nonassoc LOWER_THAN_ELSE
%nonassoc KW_ELSE

%start translation_unit

/* ========== Non-terminal Types ========== */

%type <sval> ident_or_typedef
%type <node> translation_unit external_declaration function_definition
%type <node> declaration init_declarator
%type <node> storage_class_specifier builtin_type_specifier
%type <node> unique_type_specifier type_qualifier_node function_specifier
%type <node> decl_spec_qual struct_or_union_specifier enum_specifier
%type <node> struct_declaration struct_declarator enumerator
%type <node> declarator direct_declarator paren_declarator
%type <node> paren_direct_declarator pointer parameter_declaration
%type <node> abstract_declarator direct_abstract_declarator type_name
%type <node> initializer designator opt_expression
%type <node> statement labeled_statement compound_statement
%type <node> expression_statement selection_statement iteration_statement
%type <node> jump_statement block_item
%type <node> expression assignment_expression conditional_expression
%type <node> logical_or_expression logical_and_expression
%type <node> inclusive_or_expression exclusive_or_expression and_expression
%type <node> equality_expression relational_expression shift_expression
%type <node> additive_expression multiplicative_expression cast_expression
%type <node> unary_expression postfix_expression primary_expression
%type <node> constant string_literal

%type <list> declaration_specifiers decl_spec_prefix
%type <list> decl_spec_builtin decl_spec_unique
%type <list> specifier_qualifier_list sq_qual_prefix sq_builtin sq_unique
%type <list> init_declarator_list struct_declaration_list
%type <list> struct_declarator_list enumerator_list declaration_list
%type <list> parameter_type_list parameter_list identifier_list
%type <list> argument_expression_list initializer_list
%type <list> designation_opt designator_list block_item_list

%type <op> assignment_operator unary_operator
%type <quals> type_qualifier type_qualifier_list

%%

/* =========================================================================
 * External Definitions (ISO C99 6.9, Annex A.2.4)
 * ========================================================================= */

translation_unit
    : external_declaration
        {
            $$ = ast_translation_unit(ast_list_single($1));
            parsed_ast = $$;
        }
    | translation_unit external_declaration
        {
            ast_list_append($1->data.trans_unit.decls, $2);
            $$ = $1;
            parsed_ast = $$;
        }
    ;

external_declaration
    : function_definition       { $$ = $1; }
    | declaration               { $$ = $1; }
    ;

/* C99 6.9.1: ANSI/ISO and K&R old-style function definitions */
function_definition
    : declaration_specifiers declarator
        {
            symtab_push_scope();
            register_func_params($2);
        }
      compound_statement
        {
            symtab_pop_scope();
            $$ = ast_func_def($1, $2, NULL, $4);
        }
    | declaration_specifiers declarator
        {
            symtab_push_scope();
            register_func_params($2);
        }
      declaration_list compound_statement
        {
            symtab_pop_scope();
            $$ = ast_func_def($1, $2, $4, $5);
        }
    ;

declaration_list
    : declaration
        { $$ = ast_list_single($1); }
    | declaration_list declaration
        { ast_list_append($1, $2); $$ = $1; }
    ;

/* =========================================================================
 * Declarations (ISO C99 6.7, Annex A.2.2)
 * ========================================================================= */

declaration
    : declaration_specifiers ';'
        { $$ = ast_decl($1, ast_list_new()); }
    | declaration_specifiers init_declarator_list ';'
        {
            register_declaration($1, $2);
            $$ = ast_decl($1, $2);
        }
    ;

/*
 * Factored declaration_specifiers (C99 6.7 / 6.7.2):
 * A typedef-name, struct, union, or enum cannot combine with another
 * type-specifier. Splitting builtin vs. unique type-specifier paths
 * allows redeclaring a typedef name (e.g. `int T = 1;`) unambiguously.
 */
declaration_specifiers
    : decl_spec_builtin         { $$ = $1; }
    | decl_spec_unique          { $$ = $1; }
    ;

decl_spec_qual
    : storage_class_specifier   { $$ = $1; }
    | type_qualifier_node       { $$ = $1; }
    | function_specifier        { $$ = $1; }
    ;

decl_spec_prefix
    : decl_spec_qual
        { $$ = ast_list_single($1); }
    | decl_spec_prefix decl_spec_qual
        { ast_list_append($1, $2); $$ = $1; }
    ;

decl_spec_builtin
    : builtin_type_specifier
        { $$ = ast_list_single($1); }
    | decl_spec_prefix builtin_type_specifier
        { ast_list_append($1, $2); $$ = $1; }
    | decl_spec_builtin builtin_type_specifier
        { ast_list_append($1, $2); $$ = $1; }
    | decl_spec_builtin decl_spec_qual
        { ast_list_append($1, $2); $$ = $1; }
    ;

decl_spec_unique
    : unique_type_specifier
        { $$ = ast_list_single($1); }
    | decl_spec_prefix unique_type_specifier
        { ast_list_append($1, $2); $$ = $1; }
    | decl_spec_unique decl_spec_qual
        { ast_list_append($1, $2); $$ = $1; }
    ;

init_declarator_list
    : init_declarator
        { $$ = ast_list_single($1); }
    | init_declarator_list ',' init_declarator
        { ast_list_append($1, $3); $$ = $1; }
    ;

init_declarator
    : declarator
        { $$ = ast_init_declarator($1, NULL); }
    | declarator '=' initializer
        { $$ = ast_init_declarator($1, $3); }
    ;

/* Storage class specifiers (C99 6.7.1) */
storage_class_specifier
    : KW_TYPEDEF    { $$ = ast_storage_class(SC_TYPEDEF); }
    | KW_EXTERN     { $$ = ast_storage_class(SC_EXTERN); }
    | KW_STATIC     { $$ = ast_storage_class(SC_STATIC); }
    | KW_AUTO       { $$ = ast_storage_class(SC_AUTO); }
    | KW_REGISTER   { $$ = ast_storage_class(SC_REGISTER); }
    ;

/* Type specifiers (C99 6.7.2) */
builtin_type_specifier
    : KW_VOID       { $$ = ast_type_spec(TS_VOID, NULL, NULL); }
    | KW_CHAR       { $$ = ast_type_spec(TS_CHAR, NULL, NULL); }
    | KW_SHORT      { $$ = ast_type_spec(TS_SHORT, NULL, NULL); }
    | KW_INT        { $$ = ast_type_spec(TS_INT, NULL, NULL); }
    | KW_LONG       { $$ = ast_type_spec(TS_LONG, NULL, NULL); }
    | KW_FLOAT      { $$ = ast_type_spec(TS_FLOAT, NULL, NULL); }
    | KW_DOUBLE     { $$ = ast_type_spec(TS_DOUBLE, NULL, NULL); }
    | KW_SIGNED     { $$ = ast_type_spec(TS_SIGNED, NULL, NULL); }
    | KW_UNSIGNED   { $$ = ast_type_spec(TS_UNSIGNED, NULL, NULL); }
    | KW_BOOL       { $$ = ast_type_spec(TS_BOOL, NULL, NULL); }
    | KW_COMPLEX    { $$ = ast_type_spec(TS_COMPLEX, NULL, NULL); }
    | KW_IMAGINARY  { $$ = ast_type_spec(TS_IMAGINARY, NULL, NULL); }
    ;

unique_type_specifier
    : struct_or_union_specifier
        { $$ = $1; }
    | enum_specifier
        { $$ = $1; }
    | TYPEDEF_NAME
        { $$ = ast_type_spec(TS_TYPEDEF_NAME, $1, NULL); free($1); }
    ;

/* Identifier allowed in separate namespaces (tags, members, labels) */
ident_or_typedef
    : IDENTIFIER    { $$ = $1; }
    | TYPEDEF_NAME  { $$ = $1; }
    ;

/* Struct and union specifiers (C99 6.7.2.1) */
struct_or_union_specifier
    : KW_STRUCT ident_or_typedef '{' struct_declaration_list '}'
        {
            $$ = ast_type_spec(TS_STRUCT, $2, ast_struct_spec($2, $4));
            free($2);
        }
    | KW_STRUCT '{' struct_declaration_list '}'
        { $$ = ast_type_spec(TS_STRUCT, NULL, ast_struct_spec(NULL, $3)); }
    | KW_STRUCT ident_or_typedef
        {
            $$ = ast_type_spec(TS_STRUCT, $2, ast_struct_spec($2, NULL));
            free($2);
        }
    | KW_UNION ident_or_typedef '{' struct_declaration_list '}'
        {
            $$ = ast_type_spec(TS_UNION, $2, ast_union_spec($2, $4));
            free($2);
        }
    | KW_UNION '{' struct_declaration_list '}'
        { $$ = ast_type_spec(TS_UNION, NULL, ast_union_spec(NULL, $3)); }
    | KW_UNION ident_or_typedef
        {
            $$ = ast_type_spec(TS_UNION, $2, ast_union_spec($2, NULL));
            free($2);
        }
    ;

struct_declaration_list
    : struct_declaration
        { $$ = ast_list_single($1); }
    | struct_declaration_list struct_declaration
        { ast_list_append($1, $2); $$ = $1; }
    ;

struct_declaration
    : specifier_qualifier_list struct_declarator_list ';'
        { $$ = ast_struct_decl($1, $2); }
    ;

specifier_qualifier_list
    : sq_builtin                { $$ = $1; }
    | sq_unique                 { $$ = $1; }
    ;

sq_qual_prefix
    : type_qualifier_node
        { $$ = ast_list_single($1); }
    | sq_qual_prefix type_qualifier_node
        { ast_list_append($1, $2); $$ = $1; }
    ;

sq_builtin
    : builtin_type_specifier
        { $$ = ast_list_single($1); }
    | sq_qual_prefix builtin_type_specifier
        { ast_list_append($1, $2); $$ = $1; }
    | sq_builtin builtin_type_specifier
        { ast_list_append($1, $2); $$ = $1; }
    | sq_builtin type_qualifier_node
        { ast_list_append($1, $2); $$ = $1; }
    ;

sq_unique
    : unique_type_specifier
        { $$ = ast_list_single($1); }
    | sq_qual_prefix unique_type_specifier
        { ast_list_append($1, $2); $$ = $1; }
    | sq_unique type_qualifier_node
        { ast_list_append($1, $2); $$ = $1; }
    ;

struct_declarator_list
    : struct_declarator
        { $$ = ast_list_single($1); }
    | struct_declarator_list ',' struct_declarator
        { ast_list_append($1, $3); $$ = $1; }
    ;

struct_declarator
    : declarator
        { $$ = ast_field_decl($1, NULL); }
    | ':' conditional_expression
        { $$ = ast_field_decl(NULL, $2); }
    | declarator ':' conditional_expression
        { $$ = ast_field_decl($1, $3); }
    ;

/* Enumeration specifiers (C99 6.7.2.2) */
enum_specifier
    : KW_ENUM ident_or_typedef '{' enumerator_list '}'
        {
            $$ = ast_type_spec(TS_ENUM, $2, ast_enum_spec($2, $4));
            free($2);
        }
    | KW_ENUM ident_or_typedef '{' enumerator_list ',' '}'
        {
            $$ = ast_type_spec(TS_ENUM, $2, ast_enum_spec($2, $4));
            free($2);
        }
    | KW_ENUM '{' enumerator_list '}'
        { $$ = ast_type_spec(TS_ENUM, NULL, ast_enum_spec(NULL, $3)); }
    | KW_ENUM '{' enumerator_list ',' '}'
        { $$ = ast_type_spec(TS_ENUM, NULL, ast_enum_spec(NULL, $3)); }
    | KW_ENUM ident_or_typedef
        {
            $$ = ast_type_spec(TS_ENUM, $2, ast_enum_spec($2, NULL));
            free($2);
        }
    ;

enumerator_list
    : enumerator
        { $$ = ast_list_single($1); }
    | enumerator_list ',' enumerator
        { ast_list_append($1, $3); $$ = $1; }
    ;

enumerator
    : IDENTIFIER
        {
            symtab_add($1, false);
            $$ = ast_enumerator($1, NULL);
            free($1);
        }
    | IDENTIFIER '=' conditional_expression
        {
            symtab_add($1, false);
            $$ = ast_enumerator($1, $3);
            free($1);
        }
    ;

/* Type qualifiers (C99 6.7.3) */
type_qualifier
    : KW_CONST      { $$ = TQ_CONST; }
    | KW_VOLATILE   { $$ = TQ_VOLATILE; }
    | KW_RESTRICT   { $$ = TQ_RESTRICT; }
    ;

type_qualifier_node
    : type_qualifier    { $$ = ast_type_qual($1); }
    ;

type_qualifier_list
    : type_qualifier
        { $$ = $1; }
    | type_qualifier_list type_qualifier
        { $$ = $1 | $2; }
    ;

/* Function specifier (C99 6.7.4) */
function_specifier
    : KW_INLINE     { $$ = ast_func_spec(); }
    ;

/*
 * Declarators (C99 6.7.5):
 * Per C99 6.7.5.3p11, inside `(` ... `)` a typedef-name is always taken as a
 * parameter type, not a parenthesized declarator name (e.g. `int f(int (T))`
 * declares a function pointer parameter). Splitting `paren_declarator` from
 * `declarator` encodes that rule directly in LALR(1) with zero conflicts.
 */
declarator
    : pointer direct_declarator
        { $$ = attach_pointer($1, $2); }
    | direct_declarator
        { $$ = $1; }
    ;

paren_declarator
    : pointer paren_direct_declarator
        { $$ = attach_pointer($1, $2); }
    | paren_direct_declarator
        { $$ = $1; }
    ;

paren_direct_declarator
    : IDENTIFIER
        { $$ = ast_name($1); free($1); }
    | '(' paren_declarator ')'
        { $$ = $2; }
    | paren_direct_declarator '[' ']'
        { $$ = ast_array_decl($1, NULL, false, 0, false); }
    | paren_direct_declarator '[' assignment_expression ']'
        { $$ = ast_array_decl($1, $3, false, 0, false); }
    | paren_direct_declarator '[' '*' ']'
        { $$ = ast_array_decl($1, NULL, false, 0, true); }
    | paren_direct_declarator '[' KW_STATIC assignment_expression ']'
        { $$ = ast_array_decl($1, $4, true, 0, false); }
    | paren_direct_declarator '[' KW_STATIC type_qualifier_list
      assignment_expression ']'
        { $$ = ast_array_decl($1, $5, true, $4, false); }
    | paren_direct_declarator '[' type_qualifier_list ']'
        { $$ = ast_array_decl($1, NULL, false, $3, false); }
    | paren_direct_declarator '[' type_qualifier_list assignment_expression ']'
        { $$ = ast_array_decl($1, $4, false, $3, false); }
    | paren_direct_declarator '[' type_qualifier_list KW_STATIC
      assignment_expression ']'
        { $$ = ast_array_decl($1, $5, true, $3, false); }
    | paren_direct_declarator '[' type_qualifier_list '*' ']'
        { $$ = ast_array_decl($1, NULL, false, $3, true); }
    | paren_direct_declarator '(' parameter_type_list ')'
        { $$ = ast_func_declarator($1, $3, params_are_variadic($3)); }
    | paren_direct_declarator '(' ')'
        { $$ = ast_func_declarator($1, ast_list_new(), false); }
    | paren_direct_declarator '(' identifier_list ')'
        { $$ = ast_func_declarator($1, $3, false); }
    ;

direct_declarator
    : IDENTIFIER
        { $$ = ast_name($1); free($1); }
    | TYPEDEF_NAME
        { $$ = ast_name($1); free($1); }
    | '(' paren_declarator ')'
        { $$ = $2; }
    /* Array declarators (C99 6.7.5.2) */
    | direct_declarator '[' ']'
        { $$ = ast_array_decl($1, NULL, false, 0, false); }
    | direct_declarator '[' assignment_expression ']'
        { $$ = ast_array_decl($1, $3, false, 0, false); }
    | direct_declarator '[' '*' ']'
        { $$ = ast_array_decl($1, NULL, false, 0, true); }
    | direct_declarator '[' KW_STATIC assignment_expression ']'
        { $$ = ast_array_decl($1, $4, true, 0, false); }
    | direct_declarator '[' KW_STATIC type_qualifier_list
      assignment_expression ']'
        { $$ = ast_array_decl($1, $5, true, $4, false); }
    | direct_declarator '[' type_qualifier_list ']'
        { $$ = ast_array_decl($1, NULL, false, $3, false); }
    | direct_declarator '[' type_qualifier_list assignment_expression ']'
        { $$ = ast_array_decl($1, $4, false, $3, false); }
    | direct_declarator '[' type_qualifier_list KW_STATIC
      assignment_expression ']'
        { $$ = ast_array_decl($1, $5, true, $3, false); }
    | direct_declarator '[' type_qualifier_list '*' ']'
        { $$ = ast_array_decl($1, NULL, false, $3, true); }
    /* Function declarators (C99 6.7.5.3) */
    | direct_declarator '(' parameter_type_list ')'
        { $$ = ast_func_declarator($1, $3, params_are_variadic($3)); }
    | direct_declarator '(' ')'
        { $$ = ast_func_declarator($1, ast_list_new(), false); }
    | direct_declarator '(' identifier_list ')'
        { $$ = ast_func_declarator($1, $3, false); }
    ;

pointer
    : '*'
        { $$ = ast_pointer(0, NULL); }
    | '*' type_qualifier_list
        { $$ = ast_pointer($2, NULL); }
    | '*' pointer
        { $$ = ast_pointer(0, $2); }
    | '*' type_qualifier_list pointer
        { $$ = ast_pointer($2, $3); }
    ;

parameter_type_list
    : parameter_list
        { $$ = $1; }
    | parameter_list ',' ELLIPSIS
        { ast_list_append($1, ast_ellipsis_param()); $$ = $1; }
    ;

parameter_list
    : parameter_declaration
        { $$ = ast_list_single($1); }
    | parameter_list ',' parameter_declaration
        { ast_list_append($1, $3); $$ = $1; }
    ;

parameter_declaration
    : declaration_specifiers declarator
        { $$ = ast_param($1, $2); }
    | declaration_specifiers abstract_declarator
        { $$ = ast_param($1, $2); }
    | declaration_specifiers
        { $$ = ast_param($1, NULL); }
    ;

identifier_list
    : IDENTIFIER
        { $$ = ast_list_single(ast_name($1)); free($1); }
    | identifier_list ',' IDENTIFIER
        { ast_list_append($1, ast_name($3)); free($3); $$ = $1; }
    ;

/* Type names and abstract declarators (C99 6.7.6) */
type_name
    : specifier_qualifier_list
        { $$ = ast_type_name($1, NULL); }
    | specifier_qualifier_list abstract_declarator
        { $$ = ast_type_name($1, $2); }
    ;

abstract_declarator
    : pointer
        { $$ = $1; }
    | direct_abstract_declarator
        { $$ = $1; }
    | pointer direct_abstract_declarator
        { $$ = attach_pointer($1, $2); }
    ;

direct_abstract_declarator
    : '(' abstract_declarator ')'
        { $$ = $2; }
    | '[' ']'
        { $$ = ast_array_decl(NULL, NULL, false, 0, false); }
    | '[' assignment_expression ']'
        { $$ = ast_array_decl(NULL, $2, false, 0, false); }
    | direct_abstract_declarator '[' ']'
        { $$ = ast_array_decl($1, NULL, false, 0, false); }
    | direct_abstract_declarator '[' assignment_expression ']'
        { $$ = ast_array_decl($1, $3, false, 0, false); }
    | '[' '*' ']'
        { $$ = ast_array_decl(NULL, NULL, false, 0, true); }
    | direct_abstract_declarator '[' '*' ']'
        { $$ = ast_array_decl($1, NULL, false, 0, true); }
    | '(' ')'
        { $$ = ast_func_declarator(NULL, ast_list_new(), false); }
    | '(' parameter_type_list ')'
        { $$ = ast_func_declarator(NULL, $2, params_are_variadic($2)); }
    | direct_abstract_declarator '(' ')'
        { $$ = ast_func_declarator($1, ast_list_new(), false); }
    | direct_abstract_declarator '(' parameter_type_list ')'
        { $$ = ast_func_declarator($1, $3, params_are_variadic($3)); }
    ;

/* Initializers (C99 6.7.8) */
initializer
    : assignment_expression
        { $$ = $1; }
    | '{' initializer_list '}'
        { $$ = ast_init_list($2); }
    | '{' initializer_list ',' '}'
        { $$ = ast_init_list($2); }
    ;

initializer_list
    : designation_opt initializer
        {
            $$ = ast_list_new();
            if ($1)
                ast_list_append($$, ast_designation($1, $2));
            else
                ast_list_append($$, $2);
        }
    | initializer_list ',' designation_opt initializer
        {
            if ($3)
                ast_list_append($1, ast_designation($3, $4));
            else
                ast_list_append($1, $4);
            $$ = $1;
        }
    ;

designation_opt
    : /* empty */           { $$ = NULL; }
    | designator_list '='   { $$ = $1; }
    ;

designator_list
    : designator
        { $$ = ast_list_single($1); }
    | designator_list designator
        { ast_list_append($1, $2); $$ = $1; }
    ;

designator
    : '[' conditional_expression ']'
        { $$ = ast_designator_index($2); }
    | '.' ident_or_typedef
        { $$ = ast_designator_field($2); free($2); }
    ;

/* =========================================================================
 * Statements (ISO C99 6.8, Annex A.2.3)
 * ========================================================================= */

statement
    : labeled_statement     { $$ = $1; }
    | compound_statement    { $$ = $1; }
    | expression_statement  { $$ = $1; }
    | selection_statement   { $$ = $1; }
    | iteration_statement   { $$ = $1; }
    | jump_statement        { $$ = $1; }
    ;

labeled_statement
    : ident_or_typedef ':' statement
        { $$ = ast_labeled_stmt($1, $3); free($1); }
    | KW_CASE conditional_expression ':' statement
        { $$ = ast_case_stmt($2, $4); }
    | KW_DEFAULT ':' statement
        { $$ = ast_default_stmt($3); }
    ;

compound_statement
    : '{' '}'
        { $$ = ast_compound(ast_list_new()); }
    | '{' { symtab_push_scope(); } block_item_list '}'
        {
            symtab_pop_scope();
            $$ = ast_compound($3);
        }
    ;

block_item_list
    : block_item
        { $$ = ast_list_single($1); }
    | block_item_list block_item
        { ast_list_append($1, $2); $$ = $1; }
    ;

block_item
    : declaration           { $$ = $1; }
    | statement             { $$ = $1; }
    ;

expression_statement
    : ';'
        { $$ = ast_empty_stmt(); }
    | expression ';'
        { $$ = ast_expr_stmt($1); }
    ;

selection_statement
    : KW_IF '(' expression ')' statement %prec LOWER_THAN_ELSE
        { $$ = ast_if_stmt($3, $5, NULL); }
    | KW_IF '(' expression ')' statement KW_ELSE statement
        { $$ = ast_if_stmt($3, $5, $7); }
    | KW_SWITCH '(' expression ')' statement
        { $$ = ast_switch_stmt($3, $5); }
    ;

opt_expression
    : /* empty */           { $$ = NULL; }
    | expression            { $$ = $1; }
    ;

iteration_statement
    : KW_WHILE '(' expression ')' statement
        { $$ = ast_while_stmt($3, $5); }
    | KW_DO statement KW_WHILE '(' expression ')' ';'
        { $$ = ast_do_while_stmt($2, $5); }
    | KW_FOR '(' expression_statement expression_statement opt_expression ')'
      statement
        { $$ = ast_for_stmt($3, $4, $5, $7); }
    | KW_FOR '(' { symtab_push_scope(); } declaration expression_statement
      opt_expression ')' statement
        {
            symtab_pop_scope();
            $$ = ast_for_stmt($4, $5, $6, $8);
        }
    ;

jump_statement
    : KW_GOTO ident_or_typedef ';'
        { $$ = ast_goto_stmt($2); free($2); }
    | KW_CONTINUE ';'
        { $$ = ast_continue_stmt(); }
    | KW_BREAK ';'
        { $$ = ast_break_stmt(); }
    | KW_RETURN ';'
        { $$ = ast_return_stmt(NULL); }
    | KW_RETURN expression ';'
        { $$ = ast_return_stmt($2); }
    ;

/* =========================================================================
 * Expressions (ISO C99 6.5, Annex A.2.1)
 * ========================================================================= */

expression
    : assignment_expression
        { $$ = $1; }
    | expression ',' assignment_expression
        { $$ = ast_comma($1, $3); }
    ;

assignment_expression
    : conditional_expression
        { $$ = $1; }
    | unary_expression assignment_operator assignment_expression
        { $$ = ast_assign_expr($2, $1, $3); }
    ;

assignment_operator
    : '='           { $$ = OP_ASSIGN; }
    | MUL_ASSIGN    { $$ = OP_MUL_ASSIGN; }
    | DIV_ASSIGN    { $$ = OP_DIV_ASSIGN; }
    | MOD_ASSIGN    { $$ = OP_MOD_ASSIGN; }
    | ADD_ASSIGN    { $$ = OP_ADD_ASSIGN; }
    | SUB_ASSIGN    { $$ = OP_SUB_ASSIGN; }
    | LEFT_ASSIGN   { $$ = OP_LSHIFT_ASSIGN; }
    | RIGHT_ASSIGN  { $$ = OP_RSHIFT_ASSIGN; }
    | AND_ASSIGN    { $$ = OP_AND_ASSIGN; }
    | XOR_ASSIGN    { $$ = OP_XOR_ASSIGN; }
    | OR_ASSIGN     { $$ = OP_OR_ASSIGN; }
    ;

conditional_expression
    : logical_or_expression
        { $$ = $1; }
    | logical_or_expression '?' expression ':' conditional_expression
        { $$ = ast_ternary($1, $3, $5); }
    ;

logical_or_expression
    : logical_and_expression
        { $$ = $1; }
    | logical_or_expression OR_OP logical_and_expression
        { $$ = ast_binop(OP_OR, $1, $3); }
    ;

logical_and_expression
    : inclusive_or_expression
        { $$ = $1; }
    | logical_and_expression AND_OP inclusive_or_expression
        { $$ = ast_binop(OP_AND, $1, $3); }
    ;

inclusive_or_expression
    : exclusive_or_expression
        { $$ = $1; }
    | inclusive_or_expression '|' exclusive_or_expression
        { $$ = ast_binop(OP_BITOR, $1, $3); }
    ;

exclusive_or_expression
    : and_expression
        { $$ = $1; }
    | exclusive_or_expression '^' and_expression
        { $$ = ast_binop(OP_BITXOR, $1, $3); }
    ;

and_expression
    : equality_expression
        { $$ = $1; }
    | and_expression '&' equality_expression
        { $$ = ast_binop(OP_BITAND, $1, $3); }
    ;

equality_expression
    : relational_expression
        { $$ = $1; }
    | equality_expression EQ_OP relational_expression
        { $$ = ast_binop(OP_EQ, $1, $3); }
    | equality_expression NE_OP relational_expression
        { $$ = ast_binop(OP_NE, $1, $3); }
    ;

relational_expression
    : shift_expression
        { $$ = $1; }
    | relational_expression '<' shift_expression
        { $$ = ast_binop(OP_LT, $1, $3); }
    | relational_expression '>' shift_expression
        { $$ = ast_binop(OP_GT, $1, $3); }
    | relational_expression LE_OP shift_expression
        { $$ = ast_binop(OP_LE, $1, $3); }
    | relational_expression GE_OP shift_expression
        { $$ = ast_binop(OP_GE, $1, $3); }
    ;

shift_expression
    : additive_expression
        { $$ = $1; }
    | shift_expression LEFT_OP additive_expression
        { $$ = ast_binop(OP_LSHIFT, $1, $3); }
    | shift_expression RIGHT_OP additive_expression
        { $$ = ast_binop(OP_RSHIFT, $1, $3); }
    ;

additive_expression
    : multiplicative_expression
        { $$ = $1; }
    | additive_expression '+' multiplicative_expression
        { $$ = ast_binop(OP_ADD, $1, $3); }
    | additive_expression '-' multiplicative_expression
        { $$ = ast_binop(OP_SUB, $1, $3); }
    ;

multiplicative_expression
    : cast_expression
        { $$ = $1; }
    | multiplicative_expression '*' cast_expression
        { $$ = ast_binop(OP_MUL, $1, $3); }
    | multiplicative_expression '/' cast_expression
        { $$ = ast_binop(OP_DIV, $1, $3); }
    | multiplicative_expression '%' cast_expression
        { $$ = ast_binop(OP_MOD, $1, $3); }
    ;

cast_expression
    : unary_expression
        { $$ = $1; }
    | '(' type_name ')' cast_expression
        { $$ = ast_cast($2, $4); }
    ;

unary_expression
    : postfix_expression
        { $$ = $1; }
    | INC_OP unary_expression
        { $$ = ast_unaryop(OP_PREINC, $2); }
    | DEC_OP unary_expression
        { $$ = ast_unaryop(OP_PREDEC, $2); }
    | unary_operator cast_expression
        { $$ = ast_unaryop($1, $2); }
    | KW_SIZEOF unary_expression
        { $$ = ast_sizeof_expr($2); }
    | KW_SIZEOF '(' type_name ')'
        { $$ = ast_sizeof_type($3); }
    ;

unary_operator
    : '&'   { $$ = OP_ADDROF; }
    | '*'   { $$ = OP_DEREF; }
    | '+'   { $$ = OP_POS; }
    | '-'   { $$ = OP_NEG; }
    | '~'   { $$ = OP_BITNOT; }
    | '!'   { $$ = OP_NOT; }
    ;

postfix_expression
    : primary_expression
        { $$ = $1; }
    | postfix_expression '[' expression ']'
        { $$ = ast_subscript($1, $3); }
    | postfix_expression '(' ')'
        { $$ = ast_call($1, ast_list_new()); }
    | postfix_expression '(' argument_expression_list ')'
        { $$ = ast_call($1, $3); }
    | postfix_expression '.' ident_or_typedef
        { $$ = ast_member($1, $3); free($3); }
    | postfix_expression PTR_OP ident_or_typedef
        { $$ = ast_ptrmember($1, $3); free($3); }
    | postfix_expression INC_OP
        { $$ = ast_unaryop(OP_POSTINC, $1); }
    | postfix_expression DEC_OP
        { $$ = ast_unaryop(OP_POSTDEC, $1); }
    /* Compound literals (C99 6.5.2.5) */
    | '(' type_name ')' '{' initializer_list '}'
        { $$ = ast_compound_literal($2, ast_init_list($5)); }
    | '(' type_name ')' '{' initializer_list ',' '}'
        { $$ = ast_compound_literal($2, ast_init_list($5)); }
    ;

argument_expression_list
    : assignment_expression
        { $$ = ast_list_single($1); }
    | argument_expression_list ',' assignment_expression
        { ast_list_append($1, $3); $$ = $1; }
    ;

primary_expression
    : IDENTIFIER
        { $$ = ast_name($1); free($1); }
    | constant
        { $$ = $1; }
    | string_literal
        { $$ = $1; }
    | '(' expression ')'
        { $$ = $2; }
    ;

/* Adjacent string literal concatenation (C99 5.1.1.2 Phase 6 / 6.4.5) */
string_literal
    : STRING_LITERAL
        { $$ = ast_string($1); free($1); }
    | string_literal STRING_LITERAL
        {
            size_t len1 = strlen($1->data.str_val);
            size_t len2 = strlen($2);
            char *combined = (char *)malloc(len1 + len2 + 1);
            if (!combined) {
                fprintf(stderr, "Out of memory\n");
                exit(1);
            }
            memcpy(combined, $1->data.str_val, len1);
            memcpy(combined + len1, $2, len2 + 1);
            free($1->data.str_val);
            $1->data.str_val = combined;
            free($2);
            $$ = $1;
        }
    ;

constant
    : INTEGER_CONSTANT  { $$ = ast_int($1); }
    | FLOAT_CONSTANT    { $$ = ast_float($1); }
    | CHAR_CONSTANT     { $$ = ast_char($1); }
    ;

%%

void yyerror(const char *s) {
    parse_errors++;
    fprintf(stderr, "%s:%d:%d: error: %s\n",
            lex_filename ? lex_filename : "<stdin>",
            lex_lineno, lex_col, s);
}
