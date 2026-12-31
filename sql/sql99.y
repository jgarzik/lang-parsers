%{
/*
 * sql99.y - SQL:1999 Grammar
 *
 * POSIX yacc grammar for SQL:1999, demonstrating:
 * - Query expressions with CTEs, set operations
 * - SELECT with all clauses (FROM, WHERE, GROUP BY, HAVING, ORDER BY)
 * - Joins (INNER, LEFT/RIGHT/FULL OUTER, CROSS, NATURAL)
 * - DML (INSERT, UPDATE, DELETE)
 * - DDL (CREATE/DROP TABLE/VIEW)
 * - Expressions with proper precedence
 */

#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include "ast.h"

extern int yylex(void);
extern int lex_lineno;

void yyerror(const char *s);

AstNode *parsed_ast = NULL;
%}

%union {
    long long ival;
    double dval;
    char *sval;
    AstNode *node;
    AstList *list;
    Operator op;
    JoinType jtype;
    SetOpType setop;
    DataTypeKind dtype;
    AggregateType aggtype;
    IntervalField ifield;
    RefAction refact;
    MatchType mtype;
    TrimSpec trimspec;
    QuantifierType qtype;
    GroupingType gtype;
    IsolationLevel isolevel;
    TxAccessMode txmode;
    Deferrability deferrability;
    MatchType matchtype;
    int ival_small;
    bool bval;
}

/* Literal tokens */
%token <ival> INTEGER_LITERAL
%token <dval> DECIMAL_LITERAL
%token <sval> STRING_LITERAL IDENTIFIER DELIMITED_IDENTIFIER
%token <sval> BIT_STRING_LITERAL HEX_STRING_LITERAL

/* Multi-char operators */
%token NE LE GE CONCAT DOUBLE_COLON DOUBLE_PERIOD ARROW

/* Keywords */
%token KW_ABS KW_ABSOLUTE KW_ACTION KW_ADD KW_ADMIN KW_AFTER KW_ALL KW_ALLOCATE KW_ALTER KW_AND KW_ANY KW_ARE KW_ARRAY
%token KW_AS KW_ASC KW_ASENSITIVE KW_ASSERTION KW_ASSIGNMENT KW_ASYMMETRIC KW_AT KW_ATOMIC KW_ATTRIBUTE KW_AUTHORIZATION KW_AVG
%token KW_BEFORE KW_BEGIN KW_BETWEEN KW_BIGINT KW_BINARY KW_BIT KW_BLOB
%token KW_BIT_LENGTH KW_BOOLEAN KW_BOTH KW_BREADTH KW_BY
%token KW_CALL KW_CARDINALITY KW_CASCADE KW_CASCADED KW_CASE KW_CAST KW_CATALOG KW_CHAIN KW_CHAR
%token KW_CHARACTER KW_CHAR_LENGTH KW_CHECK KW_CLOB KW_CLOSE KW_COALESCE
%token KW_COLLATE KW_COLLATION KW_COLUMN KW_COMMIT KW_COMMITTED KW_CONNECT KW_CONNECTION KW_CONSTRAINT KW_CONSTRAINTS KW_CONTAINS KW_CONTINUE
%token KW_CONVERT KW_CORRESPONDING KW_COUNT KW_CREATE KW_CROSS KW_CUBE KW_CURRENT
%token KW_CURRENT_DATE KW_CURRENT_PATH KW_CURRENT_ROLE KW_CURRENT_TIME KW_CURRENT_TIMESTAMP KW_CURRENT_USER
%token KW_CUME_DIST KW_CURSOR KW_CYCLE KW_DATA
%token KW_DATE KW_DAY KW_DEC KW_DECIMAL KW_DEALLOCATE KW_DECLARE KW_DEFAULT KW_DEFERRABLE
%token KW_DEFERRED KW_DEFINER KW_DELETE KW_DENSE_RANK KW_DEPTH KW_DEREF KW_DESC KW_DESCRIBE KW_DESCRIPTOR KW_DETERMINISTIC KW_DIAGNOSTICS KW_DISCONNECT KW_DISTINCT KW_DO
%token KW_DOMAIN KW_DOUBLE KW_DROP
%token KW_EACH KW_ELSE KW_ELSEIF KW_END KW_EQUALS KW_ESCAPE KW_EVERY KW_EXCEPT KW_EXCEPTION KW_EXCLUDE KW_EXEC
%token KW_EXECUTE KW_EXIT KW_EXISTS KW_EXTERNAL KW_EXTRACT
%token KW_FALSE KW_FETCH KW_FILTER KW_FINAL KW_FIRST KW_FIRST_VALUE KW_FLOAT KW_FOLLOWING KW_FOR KW_FOREIGN KW_FOUND KW_FREE KW_FROM
%token KW_FULL KW_FUNCTION
%token KW_GET KW_GLOBAL KW_GRANT KW_GROUP KW_GROUPING KW_GROUPS
%token KW_HANDLER KW_HAVING KW_HOLD KW_HOUR
%token KW_IDENTITY KW_IF KW_IMMEDIATE KW_IN KW_INCREMENT KW_INDEX KW_INITIALLY KW_INNER
%token KW_INOUT KW_INPUT KW_INSENSITIVE KW_INSERT KW_INSTEAD KW_INSTANTIABLE KW_INT KW_INTEGER KW_INTERSECT
%token KW_INTERVAL KW_INTO KW_INVOKER KW_IS KW_ISOLATION KW_ITERATE
%token KW_JOIN
%token KW_KEY KW_LAG KW_LANGUAGE
%token KW_LAST KW_LAST_VALUE KW_LATERAL KW_LEAD KW_LEADING KW_LEAVE KW_LEVEL KW_LEFT KW_LIKE KW_LOCAL KW_LOCALTIME
%token KW_LOCALTIMESTAMP KW_LOCATOR KW_LOOP KW_LOWER
%token KW_MAP KW_MATCH KW_MAX KW_MAXVALUE KW_MIN KW_MINVALUE KW_MINUTE KW_MOD KW_MODIFIES KW_MODULE KW_MONTH
%token KW_NAMES KW_NATIONAL KW_NATURAL KW_NCHAR KW_NCLOB KW_NVARCHAR KW_NEW KW_NEXT KW_NO
%token KW_NOCYCLE KW_NONE KW_NOT KW_NTH_VALUE KW_NTILE KW_NULL KW_NULLIF KW_NULLS KW_NUMERIC
%token KW_OCTET_LENGTH KW_OF KW_OLD KW_ON KW_ONLY KW_OPEN KW_OPTION KW_OR
%token KW_ORDER KW_ORDERING KW_ORDINALITY KW_OTHERS KW_OUT KW_OUTER KW_OUTPUT KW_OVER KW_OVERLAY KW_OVERLAPS
%token KW_PAD KW_PARTIAL KW_PARTITION KW_PATH KW_PERCENTILE_CONT KW_PERCENTILE_DISC KW_PERCENT_RANK KW_PLACING
%token KW_POSITION KW_PRECEDING KW_PRECISION KW_PREPARE KW_PRESERVE KW_PRIMARY KW_PRIOR KW_PRIVILEGES KW_PROCEDURE KW_PUBLIC
%token KW_RANGE KW_RANK KW_READ KW_READS KW_REAL KW_RECURSIVE KW_REF KW_REFERENCES KW_REFERENCING
%token KW_RELATIVE KW_RELEASE KW_RENAME KW_REPEAT KW_REPEATABLE KW_RESIGNAL KW_RESTART KW_RESTRICT KW_RESULT KW_RETURN
%token KW_RETURNS KW_REVOKE KW_RIGHT KW_ROLE KW_ROLLBACK KW_ROLLUP
%token KW_ROUTINE KW_ROW KW_ROWS KW_ROW_NUMBER
%token KW_SAVEPOINT KW_SCHEMA KW_SCOPE KW_SCROLL KW_SEARCH KW_SECOND KW_SECURITY KW_SELECT KW_SENSITIVE
%token KW_SERIALIZABLE KW_SESSION KW_SESSION_USER KW_SET KW_SETS KW_SIGNAL KW_SIMILAR KW_SIMPLE KW_SIZE KW_SMALLINT
%token KW_SOME KW_SPACE KW_SPECIFIC KW_SPECIFICTYPE KW_SQL KW_SQLEXCEPTION KW_SQLSTATE KW_SQLWARNING KW_START KW_STATE KW_STATEMENT KW_SUBSTRING KW_SUM
%token KW_SYMMETRIC KW_SYSTEM_USER
%token KW_TABLE KW_TEMPORARY KW_THEN KW_TIES KW_TIME KW_TIMESTAMP KW_TIMEZONE_HOUR
%token KW_TIMEZONE_MINUTE KW_TO KW_TRAILING KW_TRANSACTION KW_TRANSLATION KW_TRANSLATE KW_TRANSFORM KW_TRANSFORMS KW_TREAT
%token KW_TRIGGER KW_TRIM KW_TRUE KW_TYPE KW_UNBOUNDED KW_UNCOMMITTED
%token KW_UNDER KW_UNDO KW_UNION KW_UNIQUE KW_UNKNOWN KW_UNNEST KW_UNTIL KW_UPDATE KW_UPPER
%token KW_USAGE KW_USER KW_USING
%token KW_VALUE KW_VALUES KW_VARCHAR KW_VARYING KW_VIEW
%token KW_WHEN KW_WHENEVER KW_WHERE KW_WHILE KW_WINDOW KW_WITH KW_WITHIN KW_WITHOUT
%token KW_WORK KW_WRITE
%token KW_YEAR
%token KW_ZONE

/* Precedence (lowest to highest) */
/* EMPTY_CLAUSE_PREC - for resolving empty optional clause chains */
%left EMPTY_CLAUSE_PREC
/* SUBQUERY_PREC / PREFER_PARENS - below parentheses so parser prefers shifting '(' */
%left SUBQUERY_PREC
%left '(' ')'
%left KW_OR
%left KW_AND
%right KW_NOT
%nonassoc KW_IS
/* ESCAPE has higher precedence than LIKE/SIMILAR so it binds tightly */
%nonassoc KW_LIKE KW_SIMILAR
%nonassoc KW_ESCAPE
%nonassoc KW_BETWEEN KW_IN
%nonassoc '=' NE '<' '>' LE GE
%left CONCAT
%left '+' '-'
%left '*' '/' '%'
%right UMINUS UPLUS

/* Non-terminal types */
%type <node> sql_script stmt query_expr query_body query_term query_primary
%type <node> simple_table select_stmt table_expr from_clause where_clause
%type <node> group_by_clause having_clause order_by_clause order_by_clause_opt with_clause
%type <node> table_ref table_primary joined_table join_condition
%type <node> scalar_expr bool_pri predicate bit_expr simple_expr
%type <node> select_item column_ref qualified_name table_name
%type <node> case_expr case_simple case_searched when_clause
%type <node> func_expr aggregate_expr cast_expr
%type <node> subquery literal data_type cast_type interval_qualifier
%type <node> insert_stmt update_stmt delete_stmt set_clause
%type <node> create_table_stmt create_view_stmt drop_stmt
%type <node> alter_table_stmt alter_action create_schema_stmt create_domain_stmt alter_domain_stmt
%type <node> create_charset_stmt drop_charset_stmt create_collation_stmt drop_collation_stmt
%type <node> create_translation_stmt drop_translation_stmt alter_routine_stmt
%type <node> create_transform_stmt drop_transform_stmt transform_group transform_element specific_routine_designator
%type <node> create_module_stmt drop_module_stmt module_routine
%type <node> free_locator_stmt hold_locator_stmt
%type <list> transform_group_list transform_element_list module_contents module_routine_list locator_ref_list
%type <node> create_type_stmt attribute_def alter_type_stmt create_cast_stmt drop_cast_stmt
%type <node> create_assertion_stmt get_diagnostics_stmt diagnostics_item
%type <sval> diagnostics_item_name
%type <list> attribute_def_list diagnostics_item_list
%type <node> column_def column_constraint table_constraint table_element
%type <node> references_clause default_clause
%type <node> commit_stmt rollback_stmt savepoint_stmt
%type <node> set_schema_stmt set_catalog_stmt set_role_stmt set_time_zone_stmt
%type <node> set_names_stmt set_path_stmt set_session_auth_stmt set_constraints_stmt
%type <node> connect_stmt disconnect_stmt set_connection_stmt
%type <isolevel> isolation_level
%type <txmode> tx_access_mode
%type <list> constraint_name_list
%type <node> for_stmt case_stmt case_stmt_when
%type <list> case_stmt_when_list
%type <node> declare_cursor_stmt open_cursor_stmt fetch_stmt close_cursor_stmt
%type <node> grant_stmt revoke_stmt create_role_stmt drop_role_stmt
%type <node> create_trigger_stmt drop_trigger_stmt
%type <node> trigger_ref trigger_when_opt trigger_action
%type <list> trigger_referencing_opt trigger_ref_list
%type <sval> trigger_timing trigger_event
%type <bval> trigger_granularity
%type <node> create_procedure_stmt create_function_stmt drop_procedure_stmt drop_function_stmt
%type <node> call_stmt return_stmt param_decl routine_body
%type <list> param_list_opt param_list routine_characteristics
%type <sval> param_mode handler_type
%type <node> if_stmt while_stmt loop_stmt repeat_stmt leave_stmt iterate_stmt
%type <node> declare_handler_stmt signal_stmt resignal_stmt elseif_clause condition_value
%type <node> prepare_stmt execute_stmt deallocate_prepare_stmt allocate_cursor_stmt describe_stmt
%type <node> allocate_descriptor_stmt deallocate_descriptor_stmt set_descriptor_stmt get_descriptor_stmt
%type <node> descriptor_item
%type <list> descriptor_item_list
%type <list> elseif_list_opt condition_list
%type <node> window_function window_spec window_spec_details partition_clause frame_clause
%type <node> frame_start frame_bound window_def filter_clause
%type <list> window_def_list
%type <sval> frame_units frame_exclusion window_func_name
%type <node> privilege object_type grantee
%type <node> cte sort_spec grouping_element grouping_set values_clause row_constructor
%type <node> search_clause cycle_clause search_or_cycle_clause
%type <sval> recursive_search_order
%type <list> stmt_list select_list select_item_list from_list expr_list column_list
%type <list> when_clause_list cte_list sort_spec_list grouping_list grouping_set_list
%type <list> table_element_list constraint_list alter_action_list
%type <list> set_clause_list row_list identifier_list opt_column_list
%type <list> privilege_list grantee_list type_name_list
%type <sval> identifier opt_alias
%type <jtype> join_type outer_join_type
%type <setop> set_op
%type <dtype> char_type numeric_type datetime_type
%type <aggtype> aggregate_func
%type <ifield> datetime_field
%type <refact> ref_action
%type <bval> opt_all_distinct opt_recursive set_quantifier_opt
%type <bval> opt_asc_desc opt_cascade
%type <ival_small> nulls_option
%type <deferrability> deferrability_clause
%type <matchtype> match_type
%type <list> row_field_list
%type <node> row_field create_ordering_stmt drop_ordering_stmt

%start sql_script

%%

/* ========== Top Level ========== */

sql_script
    : stmt_list opt_semicolon
        { parsed_ast = ast_script($1); }
    ;

opt_semicolon
    : /* empty */
    | ';'
    ;

stmt_list
    : stmt
        { $$ = ast_list_single($1); }
    | stmt_list ';' stmt
        { ast_list_append($1, $3); $$ = $1; }
    ;

stmt
    : query_expr
        { $$ = $1; }
    | insert_stmt
        { $$ = $1; }
    | update_stmt
        { $$ = $1; }
    | delete_stmt
        { $$ = $1; }
    | create_table_stmt
        { $$ = $1; }
    | alter_table_stmt
        { $$ = $1; }
    | create_view_stmt
        { $$ = $1; }
    | create_schema_stmt
        { $$ = $1; }
    | create_domain_stmt
        { $$ = $1; }
    | alter_domain_stmt
        { $$ = $1; }
    | create_charset_stmt
        { $$ = $1; }
    | drop_charset_stmt
        { $$ = $1; }
    | create_collation_stmt
        { $$ = $1; }
    | drop_collation_stmt
        { $$ = $1; }
    | create_translation_stmt
        { $$ = $1; }
    | drop_translation_stmt
        { $$ = $1; }
    | create_transform_stmt
        { $$ = $1; }
    | drop_transform_stmt
        { $$ = $1; }
    | create_module_stmt
        { $$ = $1; }
    | drop_module_stmt
        { $$ = $1; }
    | free_locator_stmt
        { $$ = $1; }
    | hold_locator_stmt
        { $$ = $1; }
    | alter_routine_stmt
        { $$ = $1; }
    | create_ordering_stmt
        { $$ = $1; }
    | drop_ordering_stmt
        { $$ = $1; }
    | create_type_stmt
        { $$ = $1; }
    | alter_type_stmt
        { $$ = $1; }
    | create_cast_stmt
        { $$ = $1; }
    | drop_cast_stmt
        { $$ = $1; }
    | create_assertion_stmt
        { $$ = $1; }
    | get_diagnostics_stmt
        { $$ = $1; }
    | drop_stmt
        { $$ = $1; }
    | declare_cursor_stmt
        { $$ = $1; }
    | open_cursor_stmt
        { $$ = $1; }
    | fetch_stmt
        { $$ = $1; }
    | close_cursor_stmt
        { $$ = $1; }
    | grant_stmt
        { $$ = $1; }
    | revoke_stmt
        { $$ = $1; }
    | create_role_stmt
        { $$ = $1; }
    | drop_role_stmt
        { $$ = $1; }
    | create_trigger_stmt
        { $$ = $1; }
    | drop_trigger_stmt
        { $$ = $1; }
    | create_procedure_stmt
        { $$ = $1; }
    | create_function_stmt
        { $$ = $1; }
    | drop_procedure_stmt
        { $$ = $1; }
    | drop_function_stmt
        { $$ = $1; }
    | call_stmt
        { $$ = $1; }
    | return_stmt
        { $$ = $1; }
    | if_stmt
        { $$ = $1; }
    | while_stmt
        { $$ = $1; }
    | loop_stmt
        { $$ = $1; }
    | repeat_stmt
        { $$ = $1; }
    | leave_stmt
        { $$ = $1; }
    | iterate_stmt
        { $$ = $1; }
    | declare_handler_stmt
        { $$ = $1; }
    | signal_stmt
        { $$ = $1; }
    | resignal_stmt
        { $$ = $1; }
    | commit_stmt
        { $$ = $1; }
    | rollback_stmt
        { $$ = $1; }
    | savepoint_stmt
        { $$ = $1; }
    | set_schema_stmt
        { $$ = $1; }
    | set_catalog_stmt
        { $$ = $1; }
    | set_role_stmt
        { $$ = $1; }
    | set_time_zone_stmt
        { $$ = $1; }
    | set_names_stmt
        { $$ = $1; }
    | set_path_stmt
        { $$ = $1; }
    | set_session_auth_stmt
        { $$ = $1; }
    | set_constraints_stmt
        { $$ = $1; }
    | connect_stmt
        { $$ = $1; }
    | disconnect_stmt
        { $$ = $1; }
    | set_connection_stmt
        { $$ = $1; }
    | for_stmt
        { $$ = $1; }
    | case_stmt
        { $$ = $1; }
    | prepare_stmt
        { $$ = $1; }
    | execute_stmt
        { $$ = $1; }
    | deallocate_prepare_stmt
        { $$ = $1; }
    | allocate_cursor_stmt
        { $$ = $1; }
    | describe_stmt
        { $$ = $1; }
    | allocate_descriptor_stmt
        { $$ = $1; }
    | deallocate_descriptor_stmt
        { $$ = $1; }
    | set_descriptor_stmt
        { $$ = $1; }
    | get_descriptor_stmt
        { $$ = $1; }
    ;

/* ========== Query Expression ========== */

query_expr
    : with_clause query_body order_by_clause
        { $$ = ast_query($1, $2, $3); }
    | with_clause query_body
        { $$ = ast_query($1, $2, NULL); }
    | query_body order_by_clause
        { $$ = ast_query(NULL, $1, $2); }
    | query_body
        { $$ = ast_query(NULL, $1, NULL); }
    ;

with_clause
    : KW_WITH opt_recursive cte_list
        { $$ = ast_with($2, $3); }
    ;

opt_recursive
    : KW_RECURSIVE
        { $$ = true; }
    | /* empty */
        { $$ = false; }
    ;

cte_list
    : cte
        { $$ = ast_list_single($1); }
    | cte_list ',' cte
        { ast_list_append($1, $3); $$ = $1; }
    ;

cte
    : identifier opt_column_list KW_AS '(' query_expr ')' search_or_cycle_clause
        {
            if ($7 == NULL) {
                $$ = ast_cte($1, $2, $5);
            } else if ($7->kind == AST_SEARCH_CLAUSE) {
                $$ = ast_cte_full($1, $2, $5, $7, NULL);
            } else if ($7->kind == AST_CYCLE_CLAUSE) {
                $$ = ast_cte_full($1, $2, $5, NULL, $7);
            } else if ($7->kind == AST_CTE) {
                /* Combined search and cycle stored in dummy CTE - extract them */
                $$ = ast_cte_full($1, $2, $5, $7->data.cte.search_clause, $7->data.cte.cycle_clause);
            } else {
                $$ = ast_cte($1, $2, $5);
            }
            free($1);
        }
    ;

search_or_cycle_clause
    : /* empty */
        { $$ = NULL; }
    | search_clause
        { $$ = $1; }
    | cycle_clause
        { $$ = $1; }
    | search_clause cycle_clause
        {
            /* Both clauses present - wrap in dummy CTE to carry both */
            $$ = ast_cte_full(NULL, NULL, NULL, $1, $2);
        }
    ;

search_clause
    : KW_SEARCH recursive_search_order KW_BY sort_spec_list KW_SET identifier
        { $$ = ast_search_clause($2, $4, $6); free($6); }
    ;

recursive_search_order
    : KW_DEPTH KW_FIRST
        { $$ = "DEPTH FIRST"; }
    | KW_BREADTH KW_FIRST
        { $$ = "BREADTH FIRST"; }
    ;

cycle_clause
    : KW_CYCLE identifier_list KW_SET identifier KW_TO scalar_expr KW_DEFAULT scalar_expr KW_USING identifier
        { $$ = ast_cycle_clause($2, $4, $6, $8, $10); free($4); free($10); }
    ;

opt_column_list
    : '(' identifier_list ')'
        { $$ = $2; }
    | /* empty */
        { $$ = NULL; }
    ;

query_body
    : query_term
        { $$ = $1; }
    | query_body set_op opt_all_distinct query_term
        { $$ = ast_set_op($2, $3, false, NULL, $1, $4); }
    | query_body set_op opt_all_distinct KW_CORRESPONDING query_term
        { $$ = ast_set_op($2, $3, true, NULL, $1, $5); }
    | query_body set_op opt_all_distinct KW_CORRESPONDING KW_BY '(' identifier_list ')' query_term
        { $$ = ast_set_op($2, $3, true, $7, $1, $9); }
    ;

set_op
    : KW_UNION
        { $$ = SETOP_UNION; }
    | KW_INTERSECT
        { $$ = SETOP_INTERSECT; }
    | KW_EXCEPT
        { $$ = SETOP_EXCEPT; }
    ;

opt_all_distinct
    : KW_ALL
        { $$ = true; }
    | KW_DISTINCT
        { $$ = false; }
    | /* empty */
        { $$ = false; }
    ;

query_term
    : query_primary
        { $$ = $1; }
    ;

query_primary
    : simple_table
        { $$ = $1; }
    ;

simple_table
    : select_stmt
        { $$ = $1; }
    | values_clause
        { $$ = $1; }
    | KW_TABLE table_name
        { $$ = ast_select(false, false, ast_list_single(ast_select_item(ast_star(), NULL)), NULL, ast_from(ast_list_single(ast_table_ref($2, NULL, NULL, false))), NULL, NULL, NULL, NULL); }
    ;

values_clause
    : KW_VALUES row_list
        { $$ = ast_values($2); }
    ;

row_list
    : row_constructor
        { $$ = ast_list_single($1); }
    | row_list ',' row_constructor
        { ast_list_append($1, $3); $$ = $1; }
    ;

row_constructor
    : '(' expr_list ')'
        { $$ = ast_row($2); }
    | KW_ROW '(' expr_list ')'
        { $$ = ast_row($3); }
    ;

/* ========== SELECT Statement ========== */

select_stmt
    : KW_SELECT set_quantifier_opt select_list table_expr
        {
            bool is_distinct = $2;
            $$ = ast_select(is_distinct, !is_distinct && $2 == false, $3, NULL,
                            $4 ? ((AstNode*)$4)->data.select_stmt.from : NULL,
                            $4 ? ((AstNode*)$4)->data.select_stmt.where : NULL,
                            $4 ? ((AstNode*)$4)->data.select_stmt.group_by : NULL,
                            $4 ? ((AstNode*)$4)->data.select_stmt.having : NULL,
                            $4 ? ((AstNode*)$4)->data.select_stmt.window_defs : NULL);
        }
    | KW_SELECT set_quantifier_opt select_list KW_INTO identifier_list table_expr
        {
            bool is_distinct = $2;
            $$ = ast_select(is_distinct, !is_distinct && $2 == false, $3, $5,
                            $6 ? ((AstNode*)$6)->data.select_stmt.from : NULL,
                            $6 ? ((AstNode*)$6)->data.select_stmt.where : NULL,
                            $6 ? ((AstNode*)$6)->data.select_stmt.group_by : NULL,
                            $6 ? ((AstNode*)$6)->data.select_stmt.having : NULL,
                            $6 ? ((AstNode*)$6)->data.select_stmt.window_defs : NULL);
        }
    | KW_SELECT set_quantifier_opt select_list
        { $$ = ast_select($2, false, $3, NULL, NULL, NULL, NULL, NULL, NULL); }
    ;

set_quantifier_opt
    : KW_DISTINCT
        { $$ = true; }
    | KW_ALL
        { $$ = false; }
    | /* empty */
        { $$ = false; }
    ;

select_list
    : '*'
        { $$ = ast_list_single(ast_select_item(ast_star(), NULL)); }
    | select_item_list
        { $$ = $1; }
    ;

select_item_list
    : select_item
        { $$ = ast_list_single($1); }
    | select_item_list ',' select_item
        { ast_list_append($1, $3); $$ = $1; }
    ;

select_item
    : scalar_expr opt_alias
        { $$ = ast_select_item($1, $2); if ($2) free($2); }
    | identifier '.' '*'
        {
            AstList *parts = ast_list_single(ast_ident($1));
            $$ = ast_select_item(ast_qualified_star(parts), NULL);
            free($1);
        }
    | identifier '.' identifier '.' '*'
        {
            AstList *parts = ast_list_new();
            ast_list_append(parts, ast_ident($1));
            ast_list_append(parts, ast_ident($3));
            $$ = ast_select_item(ast_qualified_star(parts), NULL);
            free($1); free($3);
        }
    ;

opt_alias
    : KW_AS identifier
        { $$ = $2; }
    | identifier
        { $$ = $1; }
    | /* empty */
        { $$ = NULL; }
    ;

/*
 * table_expr - FROM clause with optional WHERE, GROUP BY, HAVING, WINDOW
 * Uses explicit enumeration to avoid conflicts from empty alternatives.
 * Order matters: longest rules first.
 */
table_expr
    /* With WINDOW clause */
    : from_clause KW_WHERE scalar_expr KW_GROUP KW_BY grouping_list KW_HAVING scalar_expr KW_WINDOW window_def_list
        {
            $$ = ast_select(false, false, NULL, NULL, $1, ast_where($3), ast_group_by($6), ast_having($8), $10);
        }
    | from_clause KW_WHERE scalar_expr KW_GROUP KW_BY grouping_list KW_WINDOW window_def_list
        {
            $$ = ast_select(false, false, NULL, NULL, $1, ast_where($3), ast_group_by($6), NULL, $8);
        }
    | from_clause KW_WHERE scalar_expr KW_HAVING scalar_expr KW_WINDOW window_def_list
        {
            $$ = ast_select(false, false, NULL, NULL, $1, ast_where($3), NULL, ast_having($5), $7);
        }
    | from_clause KW_WHERE scalar_expr KW_WINDOW window_def_list
        {
            $$ = ast_select(false, false, NULL, NULL, $1, ast_where($3), NULL, NULL, $5);
        }
    | from_clause KW_GROUP KW_BY grouping_list KW_HAVING scalar_expr KW_WINDOW window_def_list
        {
            $$ = ast_select(false, false, NULL, NULL, $1, NULL, ast_group_by($4), ast_having($6), $8);
        }
    | from_clause KW_GROUP KW_BY grouping_list KW_WINDOW window_def_list
        {
            $$ = ast_select(false, false, NULL, NULL, $1, NULL, ast_group_by($4), NULL, $6);
        }
    | from_clause KW_HAVING scalar_expr KW_WINDOW window_def_list
        {
            $$ = ast_select(false, false, NULL, NULL, $1, NULL, NULL, ast_having($3), $5);
        }
    | from_clause KW_WINDOW window_def_list
        {
            $$ = ast_select(false, false, NULL, NULL, $1, NULL, NULL, NULL, $3);
        }
    /* Without WINDOW clause */
    | from_clause KW_WHERE scalar_expr KW_GROUP KW_BY grouping_list KW_HAVING scalar_expr
        {
            $$ = ast_select(false, false, NULL, NULL, $1, ast_where($3), ast_group_by($6), ast_having($8), NULL);
        }
    | from_clause KW_WHERE scalar_expr KW_GROUP KW_BY grouping_list
        {
            $$ = ast_select(false, false, NULL, NULL, $1, ast_where($3), ast_group_by($6), NULL, NULL);
        }
    | from_clause KW_WHERE scalar_expr KW_HAVING scalar_expr
        {
            $$ = ast_select(false, false, NULL, NULL, $1, ast_where($3), NULL, ast_having($5), NULL);
        }
    | from_clause KW_WHERE scalar_expr
        {
            $$ = ast_select(false, false, NULL, NULL, $1, ast_where($3), NULL, NULL, NULL);
        }
    | from_clause KW_GROUP KW_BY grouping_list KW_HAVING scalar_expr
        {
            $$ = ast_select(false, false, NULL, NULL, $1, NULL, ast_group_by($4), ast_having($6), NULL);
        }
    | from_clause KW_GROUP KW_BY grouping_list
        {
            $$ = ast_select(false, false, NULL, NULL, $1, NULL, ast_group_by($4), NULL, NULL);
        }
    | from_clause KW_HAVING scalar_expr
        {
            $$ = ast_select(false, false, NULL, NULL, $1, NULL, NULL, ast_having($3), NULL);
        }
    | from_clause
        {
            $$ = ast_select(false, false, NULL, NULL, $1, NULL, NULL, NULL, NULL);
        }
    ;

/* ========== FROM Clause ========== */

from_clause
    : KW_FROM from_list
        { $$ = ast_from($2); }
    ;

from_list
    : table_ref
        { $$ = ast_list_single($1); }
    | from_list ',' table_ref
        { ast_list_append($1, $3); $$ = $1; }
    ;

table_ref
    : table_primary
        { $$ = $1; }
    | joined_table
        { $$ = $1; }
    ;

table_primary
    : table_name opt_alias
        { $$ = ast_table_ref($1, $2, NULL, false); if ($2) free($2); }
    | KW_ONLY '(' table_name ')' opt_alias
        { $$ = ast_table_ref($3, $5, NULL, true); if ($5) free($5); }
    | '(' query_expr ')' KW_AS identifier opt_column_list
        { $$ = ast_derived_table($2, $5, $6); free($5); }
    | '(' query_expr ')' identifier opt_column_list
        { $$ = ast_derived_table($2, $4, $5); free($4); }
    | KW_LATERAL '(' query_expr ')' KW_AS identifier
        { $$ = ast_table_ref(ast_lateral($3), $6, NULL, false); free($6); }
    | '(' joined_table ')'
        { $$ = $2; }
    /* UNNEST: UNNEST(collection) [WITH ORDINALITY] [ [AS] alias [(col_list)] ] */
    | KW_UNNEST '(' scalar_expr ')' opt_alias opt_column_list
        { $$ = ast_table_ref(ast_unnest($3, false), $5, $6, false); if ($5) free($5); }
    | KW_UNNEST '(' scalar_expr ')' KW_WITH KW_ORDINALITY opt_alias opt_column_list
        { $$ = ast_table_ref(ast_unnest($3, true), $7, $8, false); if ($7) free($7); }
    ;

joined_table
    : table_ref KW_CROSS KW_JOIN table_primary
        { $$ = ast_join(JOIN_CROSS, $1, $4, NULL); }
    /* Note: UNION JOIN (SQL:1999) is not supported due to grammar conflict with
       UNION set operations. UNION JOIN was deprecated in SQL:2003. */
    | table_ref join_type KW_JOIN table_ref join_condition
        { $$ = ast_join($2, $1, $4, $5); }
    | table_ref KW_JOIN table_ref join_condition
        { $$ = ast_join(JOIN_INNER, $1, $3, $4); }
    | table_ref KW_NATURAL join_type KW_JOIN table_primary
        { $$ = ast_join(JOIN_NATURAL, $1, $5, NULL); }
    | table_ref KW_NATURAL KW_JOIN table_primary
        { $$ = ast_join(JOIN_NATURAL, $1, $4, NULL); }
    ;

join_type
    : KW_INNER
        { $$ = JOIN_INNER; }
    | outer_join_type KW_OUTER
        { $$ = $1; }
    | outer_join_type
        { $$ = $1; }
    ;

outer_join_type
    : KW_LEFT
        { $$ = JOIN_LEFT; }
    | KW_RIGHT
        { $$ = JOIN_RIGHT; }
    | KW_FULL
        { $$ = JOIN_FULL; }
    ;

join_condition
    : KW_ON scalar_expr
        { $$ = ast_join_on($2); }
    | KW_USING '(' identifier_list ')'
        {
            AstList *cols = ast_list_new();
            for (int i = 0; i < $3->count; i++) {
                ast_list_append(cols, $3->items[i]);
            }
            $$ = ast_join_using(cols);
        }
    ;

/* ========== WHERE Clause ========== */

where_clause
    : KW_WHERE scalar_expr
        { $$ = ast_where($2); }
    | /* empty */
        { $$ = NULL; }
    ;

/* ========== GROUP BY Clause ========== */

group_by_clause
    : KW_GROUP KW_BY grouping_list
        { $$ = ast_group_by($3); }
    | /* empty */
        { $$ = NULL; }
    ;

grouping_list
    : grouping_element
        { $$ = ast_list_single($1); }
    | grouping_list ',' grouping_element
        { ast_list_append($1, $3); $$ = $1; }
    ;

grouping_element
    : column_ref
        { $$ = ast_grouping_elem(GRP_COLUMN, ast_list_single($1)); }
    | KW_ROLLUP '(' column_list ')'
        { $$ = ast_grouping_elem(GRP_ROLLUP, $3); }
    | KW_CUBE '(' column_list ')'
        { $$ = ast_grouping_elem(GRP_CUBE, $3); }
    | KW_GROUPING KW_SETS '(' grouping_set_list ')'
        { $$ = ast_grouping_elem(GRP_GROUPING_SETS, $4); }
    | '(' ')'
        { $$ = ast_grouping_elem(GRP_EMPTY, NULL); }
    | '(' column_list ')'
        { $$ = ast_grouping_elem(GRP_COLUMNS, $2); }
    ;

/* Grouping set list for GROUPING SETS clause */
grouping_set_list
    : grouping_set
        { $$ = ast_list_single($1); }
    | grouping_set_list ',' grouping_set
        { ast_list_append($1, $3); $$ = $1; }
    ;

grouping_set
    : '(' ')'
        { $$ = ast_grouping_elem(GRP_EMPTY, NULL); }
    | '(' column_list ')'
        { $$ = ast_grouping_elem(GRP_COLUMNS, $2); }
    ;

/* ========== HAVING Clause ========== */

having_clause
    : KW_HAVING scalar_expr
        { $$ = ast_having($2); }
    | /* empty */
        { $$ = NULL; }
    ;

/* ========== ORDER BY Clause ========== */

order_by_clause
    : KW_ORDER KW_BY sort_spec_list
        { $$ = ast_order_by($3); }
    ;

order_by_clause_opt
    : /* empty */
        { $$ = NULL; }
    | order_by_clause
        { $$ = $1; }
    ;

sort_spec_list
    : sort_spec
        { $$ = ast_list_single($1); }
    | sort_spec_list ',' sort_spec
        { ast_list_append($1, $3); $$ = $1; }
    ;

sort_spec
    : scalar_expr opt_asc_desc nulls_option
        {
            bool nulls_first = false, nulls_last = false;
            if ($3 == 1) nulls_first = true;
            else if ($3 == 2) nulls_last = true;
            $$ = ast_sort_spec($1, $2, nulls_first, nulls_last);
        }
    ;

opt_asc_desc
    : KW_ASC
        { $$ = false; }
    | KW_DESC
        { $$ = true; }
    | /* empty */
        { $$ = false; }
    ;

nulls_option
    : KW_NULLS KW_FIRST
        { $$ = 1; }
    | KW_NULLS KW_LAST
        { $$ = 2; }
    | /* empty */
        { $$ = 0; }
    ;

/* ========== Expressions ========== */

/*
 * Expression hierarchy following MySQL's layered approach:
 *   scalar_expr  (AND, OR, NOT - boolean connectives)
 *     → bool_pri   (IS NULL/TRUE/FALSE, comparisons, quantified comparisons)
 *       → predicate  (BETWEEN, IN, LIKE, SIMILAR, EXISTS, UNIQUE)
 *         → bit_expr   (arithmetic operators, concatenation)
 *           → simple_expr (literals, columns, functions, parens, subquery)
 *
 * Key insight: BETWEEN/IN/LIKE are at predicate level, separate from AND/OR.
 * This naturally resolves "a BETWEEN b AND c AND d" - the second AND is boolean.
 */

scalar_expr
    : scalar_expr KW_OR scalar_expr
        { $$ = ast_binop(OP_OR, $1, $3); }
    | scalar_expr KW_AND scalar_expr
        { $$ = ast_binop(OP_AND, $1, $3); }
    | KW_NOT scalar_expr
        { $$ = ast_unaryop(OP_NOT, $2); }
    | bool_pri
        { $$ = $1; }
    ;

bool_pri
    : bool_pri KW_IS KW_NULL
        { $$ = ast_is_null($1, false); }
    | bool_pri KW_IS KW_NOT KW_NULL
        { $$ = ast_is_null($1, true); }
    | bool_pri KW_IS KW_TRUE
        { $$ = ast_is_bool($1, AST_IS_TRUE); }
    | bool_pri KW_IS KW_NOT KW_TRUE
        { $$ = ast_is_bool($1, AST_IS_NOT_TRUE); }
    | bool_pri KW_IS KW_FALSE
        { $$ = ast_is_bool($1, AST_IS_FALSE); }
    | bool_pri KW_IS KW_NOT KW_FALSE
        { $$ = ast_is_bool($1, AST_IS_NOT_FALSE); }
    | bool_pri KW_IS KW_UNKNOWN
        { $$ = ast_is_bool($1, AST_IS_UNKNOWN); }
    | bool_pri KW_IS KW_NOT KW_UNKNOWN
        { $$ = ast_is_bool($1, AST_IS_NOT_UNKNOWN); }
    /* IS [NOT] DISTINCT FROM predicate */
    | bool_pri KW_IS KW_DISTINCT KW_FROM bool_pri
        { $$ = ast_is_distinct_from($1, $5); }
    | bool_pri KW_IS KW_NOT KW_DISTINCT KW_FROM bool_pri
        { $$ = ast_is_not_distinct_from($1, $6); }
    /* TYPE predicate: IS [NOT] OF */
    | bool_pri KW_IS KW_OF '(' type_name_list ')'
        { $$ = ast_is_of($1, $5, false); }
    | bool_pri KW_IS KW_NOT KW_OF '(' type_name_list ')'
        { $$ = ast_is_of($1, $6, true); }
    /* Comparisons */
    | bool_pri '=' predicate
        { $$ = ast_binop(OP_EQ, $1, $3); }
    | bool_pri NE predicate
        { $$ = ast_binop(OP_NE, $1, $3); }
    | bool_pri '<' predicate
        { $$ = ast_binop(OP_LT, $1, $3); }
    | bool_pri '>' predicate
        { $$ = ast_binop(OP_GT, $1, $3); }
    | bool_pri LE predicate
        { $$ = ast_binop(OP_LE, $1, $3); }
    | bool_pri GE predicate
        { $$ = ast_binop(OP_GE, $1, $3); }
    /* Quantified comparisons */
    | bool_pri '=' KW_ANY subquery
        { $$ = ast_quantified_comp(OP_EQ, QUANT_ANY, $1, $4); }
    | bool_pri '=' KW_SOME subquery
        { $$ = ast_quantified_comp(OP_EQ, QUANT_SOME, $1, $4); }
    | bool_pri '=' KW_ALL subquery
        { $$ = ast_quantified_comp(OP_EQ, QUANT_ALL, $1, $4); }
    | bool_pri NE KW_ANY subquery
        { $$ = ast_quantified_comp(OP_NE, QUANT_ANY, $1, $4); }
    | bool_pri NE KW_SOME subquery
        { $$ = ast_quantified_comp(OP_NE, QUANT_SOME, $1, $4); }
    | bool_pri NE KW_ALL subquery
        { $$ = ast_quantified_comp(OP_NE, QUANT_ALL, $1, $4); }
    | bool_pri '<' KW_ANY subquery
        { $$ = ast_quantified_comp(OP_LT, QUANT_ANY, $1, $4); }
    | bool_pri '<' KW_SOME subquery
        { $$ = ast_quantified_comp(OP_LT, QUANT_SOME, $1, $4); }
    | bool_pri '<' KW_ALL subquery
        { $$ = ast_quantified_comp(OP_LT, QUANT_ALL, $1, $4); }
    | bool_pri '>' KW_ANY subquery
        { $$ = ast_quantified_comp(OP_GT, QUANT_ANY, $1, $4); }
    | bool_pri '>' KW_SOME subquery
        { $$ = ast_quantified_comp(OP_GT, QUANT_SOME, $1, $4); }
    | bool_pri '>' KW_ALL subquery
        { $$ = ast_quantified_comp(OP_GT, QUANT_ALL, $1, $4); }
    | bool_pri LE KW_ANY subquery
        { $$ = ast_quantified_comp(OP_LE, QUANT_ANY, $1, $4); }
    | bool_pri LE KW_SOME subquery
        { $$ = ast_quantified_comp(OP_LE, QUANT_SOME, $1, $4); }
    | bool_pri LE KW_ALL subquery
        { $$ = ast_quantified_comp(OP_LE, QUANT_ALL, $1, $4); }
    | bool_pri GE KW_ANY subquery
        { $$ = ast_quantified_comp(OP_GE, QUANT_ANY, $1, $4); }
    | bool_pri GE KW_SOME subquery
        { $$ = ast_quantified_comp(OP_GE, QUANT_SOME, $1, $4); }
    | bool_pri GE KW_ALL subquery
        { $$ = ast_quantified_comp(OP_GE, QUANT_ALL, $1, $4); }
    | predicate
        { $$ = $1; }
    ;

predicate
    : bit_expr KW_BETWEEN bit_expr KW_AND predicate
        { $$ = ast_between($1, $3, $5, false, false); }
    | bit_expr KW_NOT KW_BETWEEN bit_expr KW_AND predicate
        { $$ = ast_between($1, $4, $6, true, false); }
    | bit_expr KW_BETWEEN KW_ASYMMETRIC bit_expr KW_AND predicate
        { $$ = ast_between($1, $4, $6, false, false); }
    | bit_expr KW_NOT KW_BETWEEN KW_ASYMMETRIC bit_expr KW_AND predicate
        { $$ = ast_between($1, $5, $7, true, false); }
    | bit_expr KW_BETWEEN KW_SYMMETRIC bit_expr KW_AND predicate
        { $$ = ast_between($1, $4, $6, false, true); }
    | bit_expr KW_NOT KW_BETWEEN KW_SYMMETRIC bit_expr KW_AND predicate
        { $$ = ast_between($1, $5, $7, true, true); }
    | bit_expr KW_IN '(' expr_list ')'
        { $$ = ast_in_list($1, $4, false); }
    | bit_expr KW_NOT KW_IN '(' expr_list ')'
        { $$ = ast_in_list($1, $5, true); }
    | bit_expr KW_IN subquery
        { $$ = ast_in_subquery($1, $3, false); }
    | bit_expr KW_NOT KW_IN subquery
        { $$ = ast_in_subquery($1, $4, true); }
    | bit_expr KW_LIKE simple_expr KW_ESCAPE simple_expr
        { $$ = ast_like($1, $3, $5, false); }
    | bit_expr KW_LIKE simple_expr
        { $$ = ast_like($1, $3, NULL, false); }
    | bit_expr KW_NOT KW_LIKE simple_expr KW_ESCAPE simple_expr
        { $$ = ast_like($1, $4, $6, true); }
    | bit_expr KW_NOT KW_LIKE simple_expr
        { $$ = ast_like($1, $4, NULL, true); }
    | bit_expr KW_SIMILAR KW_TO simple_expr KW_ESCAPE simple_expr
        { $$ = ast_similar_to($1, $4, $6, false); }
    | bit_expr KW_SIMILAR KW_TO simple_expr
        { $$ = ast_similar_to($1, $4, NULL, false); }
    | bit_expr KW_NOT KW_SIMILAR KW_TO simple_expr KW_ESCAPE simple_expr
        { $$ = ast_similar_to($1, $5, $7, true); }
    | bit_expr KW_NOT KW_SIMILAR KW_TO simple_expr
        { $$ = ast_similar_to($1, $5, NULL, true); }
    | KW_EXISTS subquery
        { $$ = ast_exists($2); }
    | KW_UNIQUE subquery
        { $$ = ast_unique_pred($2); }
    /* MATCH predicate */
    | bit_expr KW_MATCH subquery
        { $$ = ast_match_pred($1, $3, false, MATCH_SIMPLE); }
    | bit_expr KW_MATCH KW_UNIQUE subquery
        { $$ = ast_match_pred($1, $4, true, MATCH_SIMPLE); }
    | bit_expr KW_MATCH KW_SIMPLE subquery
        { $$ = ast_match_pred($1, $4, false, MATCH_SIMPLE); }
    | bit_expr KW_MATCH KW_PARTIAL subquery
        { $$ = ast_match_pred($1, $4, false, MATCH_PARTIAL); }
    | bit_expr KW_MATCH KW_FULL subquery
        { $$ = ast_match_pred($1, $4, false, MATCH_FULL); }
    | bit_expr KW_MATCH KW_UNIQUE KW_SIMPLE subquery
        { $$ = ast_match_pred($1, $5, true, MATCH_SIMPLE); }
    | bit_expr KW_MATCH KW_UNIQUE KW_PARTIAL subquery
        { $$ = ast_match_pred($1, $5, true, MATCH_PARTIAL); }
    | bit_expr KW_MATCH KW_UNIQUE KW_FULL subquery
        { $$ = ast_match_pred($1, $5, true, MATCH_FULL); }
    /* OVERLAPS predicate (SQL:1999) - for datetime overlap testing */
    | bit_expr KW_OVERLAPS bit_expr
        { $$ = ast_overlaps($1, $3); }
    | bit_expr
        { $$ = $1; }
    ;

bit_expr
    : bit_expr CONCAT bit_expr
        { $$ = ast_binop(OP_CONCAT, $1, $3); }
    | bit_expr '+' bit_expr
        { $$ = ast_binop(OP_ADD, $1, $3); }
    | bit_expr '-' bit_expr
        { $$ = ast_binop(OP_SUB, $1, $3); }
    | bit_expr '*' bit_expr
        { $$ = ast_binop(OP_MUL, $1, $3); }
    | bit_expr '/' bit_expr
        { $$ = ast_binop(OP_DIV, $1, $3); }
    | bit_expr '%' bit_expr
        { $$ = ast_binop(OP_MOD, $1, $3); }
    | '-' bit_expr %prec UMINUS
        { $$ = ast_unaryop(OP_UNARY_MINUS, $2); }
    | '+' bit_expr %prec UPLUS
        { $$ = ast_unaryop(OP_UNARY_PLUS, $2); }
    /* COLLATE: apply collation to expression */
    | bit_expr KW_COLLATE identifier
        { $$ = ast_collate($1, $3); free($3); }
    /* Array subscript: array[index] */
    | bit_expr '[' scalar_expr ']'
        { $$ = ast_array_subscript($1, $3); }
    /* AT TIME ZONE: convert datetime to specified time zone */
    | bit_expr KW_AT KW_TIME KW_ZONE scalar_expr
        { $$ = ast_at_time_zone($1, $5); }
    /* AT LOCAL: convert to session time zone */
    | bit_expr KW_AT KW_LOCAL
        { $$ = ast_at_local($1); }
    | simple_expr
        { $$ = $1; }
    ;

simple_expr
    : literal
        { $$ = $1; }
    | column_ref
        { $$ = $1; }
    | func_expr
        { $$ = $1; }
    | aggregate_expr
        { $$ = $1; }
    | window_function
        { $$ = $1; }
    | cast_expr
        { $$ = $1; }
    | case_expr
        { $$ = $1; }
    | '(' scalar_expr ')'
        { $$ = $2; }
    | subquery
        { $$ = $1; }
    | KW_NULL
        { $$ = ast_null_lit(); }
    | KW_TRUE
        { $$ = ast_bool_lit(1); }
    | KW_FALSE
        { $$ = ast_bool_lit(0); }
    | KW_UNKNOWN
        { $$ = ast_ident("UNKNOWN"); }
    | KW_DEFAULT
        { $$ = ast_ident("DEFAULT"); }
    | KW_VALUE
        { $$ = ast_ident("VALUE"); }
    | KW_ROW '(' expr_list ')'
        { $$ = ast_row($3); }
    /* Array constructor: ARRAY[elem1, elem2, ...] */
    | KW_ARRAY '[' expr_list ']'
        { $$ = ast_array_constructor($3); }
    | KW_ARRAY '[' ']'
        { $$ = ast_array_constructor(NULL); }
    /* NEW expression: NEW type(args) */
    | KW_NEW identifier '(' ')'
        { $$ = ast_new_expr($2, NULL); free($2); }
    | KW_NEW identifier '(' expr_list ')'
        { $$ = ast_new_expr($2, $4); free($2); }
    /* Method invocation: expr.method(args) */
    | simple_expr '.' identifier '(' ')'
        { $$ = ast_method_invocation($1, $3, NULL); free($3); }
    | simple_expr '.' identifier '(' expr_list ')'
        { $$ = ast_method_invocation($1, $3, $5); free($3); }
    /* SPECIFICTYPE method for UDTs (SQL:1999) */
    | simple_expr '.' KW_SPECIFICTYPE
        { $$ = ast_specifictype($1); }
    /* Dereference operator: expr -> attr */
    | simple_expr ARROW identifier
        { $$ = ast_dereference_op($1, $3); free($3); }
    ;

/*
 * Subquery - parenthesized query expression.
 * Uses %prec SUBQUERY_PREC (lower than parentheses) so parser
 * prefers '(' scalar_expr ')' over '(' query_expr ')' when ambiguous.
 */
subquery
    : '(' query_expr ')' %prec SUBQUERY_PREC
        { $$ = ast_subquery($2); }
    ;

/* ========== Literals ========== */

literal
    : INTEGER_LITERAL
        { $$ = ast_int_lit($1); }
    | DECIMAL_LITERAL
        { $$ = ast_decimal_lit($1); }
    | STRING_LITERAL
        { $$ = ast_string_lit($1); free($1); }
    | BIT_STRING_LITERAL
        { $$ = ast_bit_lit($1); free($1); }
    | HEX_STRING_LITERAL
        { $$ = ast_hex_lit($1); free($1); }
    | KW_DATE STRING_LITERAL
        { $$ = ast_date_lit($2); free($2); }
    | KW_TIME STRING_LITERAL
        { $$ = ast_time_lit($2); free($2); }
    | KW_TIMESTAMP STRING_LITERAL
        { $$ = ast_timestamp_lit($2); free($2); }
    | KW_INTERVAL STRING_LITERAL interval_qualifier
        { $$ = ast_interval_lit($2); free($2); }
    ;

/* ========== Column and Table References ========== */

column_ref
    : identifier
        { $$ = ast_column_ref(ast_list_single(ast_ident($1))); free($1); }
    | identifier '.' identifier
        {
            AstList *parts = ast_list_new();
            ast_list_append(parts, ast_ident($1));
            ast_list_append(parts, ast_ident($3));
            $$ = ast_column_ref(parts);
            free($1); free($3);
        }
    | identifier '.' identifier '.' identifier
        {
            AstList *parts = ast_list_new();
            ast_list_append(parts, ast_ident($1));
            ast_list_append(parts, ast_ident($3));
            ast_list_append(parts, ast_ident($5));
            $$ = ast_column_ref(parts);
            free($1); free($3); free($5);
        }
    /* Method invocation on identifier: obj.method() */
    | identifier '.' identifier '(' ')'
        {
            AstNode *obj = ast_column_ref(ast_list_single(ast_ident($1)));
            $$ = ast_method_invocation(obj, $3, NULL);
            free($1); free($3);
        }
    | identifier '.' identifier '(' expr_list ')'
        {
            AstNode *obj = ast_column_ref(ast_list_single(ast_ident($1)));
            $$ = ast_method_invocation(obj, $3, $5);
            free($1); free($3);
        }
    /* SPECIFICTYPE on identifier: entity.SPECIFICTYPE */
    | identifier '.' KW_SPECIFICTYPE
        {
            AstNode *obj = ast_column_ref(ast_list_single(ast_ident($1)));
            $$ = ast_specifictype(obj);
            free($1);
        }
    /* SPECIFICTYPE on qualified name: table.column.SPECIFICTYPE */
    | identifier '.' identifier '.' KW_SPECIFICTYPE
        {
            AstList *parts = ast_list_new();
            ast_list_append(parts, ast_ident($1));
            ast_list_append(parts, ast_ident($3));
            AstNode *obj = ast_column_ref(parts);
            $$ = ast_specifictype(obj);
            free($1); free($3);
        }
    ;

qualified_name
    : identifier
        { $$ = ast_qualified_name(ast_list_single(ast_ident($1))); free($1); }
    | identifier '.' identifier
        {
            AstList *parts = ast_list_new();
            ast_list_append(parts, ast_ident($1));
            ast_list_append(parts, ast_ident($3));
            $$ = ast_qualified_name(parts);
            free($1); free($3);
        }
    | identifier '.' identifier '.' identifier
        {
            AstList *parts = ast_list_new();
            ast_list_append(parts, ast_ident($1));
            ast_list_append(parts, ast_ident($3));
            ast_list_append(parts, ast_ident($5));
            $$ = ast_qualified_name(parts);
            free($1); free($3); free($5);
        }
    ;

table_name
    : qualified_name
        { $$ = $1; }
    ;

identifier
    : IDENTIFIER
        { $$ = $1; }
    | DELIMITED_IDENTIFIER
        { $$ = $1; }
    | KW_ADMIN
        { $$ = strdup("ADMIN"); }
    | KW_CATALOG
        { $$ = strdup("CATALOG"); }
    | KW_CONSTRAINTS
        { $$ = strdup("CONSTRAINTS"); }
    | KW_DATA
        { $$ = strdup("DATA"); }
    | KW_NAMES
        { $$ = strdup("NAMES"); }
    | KW_PATH
        { $$ = strdup("PATH"); }
    | KW_PUBLIC
        { $$ = strdup("PUBLIC"); }
    | KW_LEVEL
        { $$ = strdup("LEVEL"); }
    | KW_STATE
        { $$ = strdup("STATE"); }
    | KW_MAP
        { $$ = strdup("MAP"); }
    | KW_EQUALS
        { $$ = strdup("EQUALS"); }
    | KW_ORDERING
        { $$ = strdup("ORDERING"); }
    | KW_SCOPE
        { $$ = strdup("SCOPE"); }
    | KW_TYPE
        { $$ = strdup("TYPE"); }
    | KW_PRECISION
        { $$ = strdup("PRECISION"); }
    | KW_ADD
        { $$ = strdup("ADD"); }
    ;

identifier_list
    : identifier
        { $$ = ast_list_single(ast_ident($1)); free($1); }
    | identifier_list ',' identifier
        { ast_list_append($1, ast_ident($3)); free($3); $$ = $1; }
    ;

column_list
    : column_ref
        { $$ = ast_list_single($1); }
    | column_list ',' column_ref
        { ast_list_append($1, $3); $$ = $1; }
    ;

expr_list
    : scalar_expr
        { $$ = ast_list_single($1); }
    | expr_list ',' scalar_expr
        { ast_list_append($1, $3); $$ = $1; }
    ;

/* ========== Functions ========== */

func_expr
    : identifier '(' ')'
        { $$ = ast_func_call($1, NULL); free($1); }
    | identifier '(' expr_list ')'
        { $$ = ast_func_call($1, $3); free($1); }
    /* Static method: Type::method() */
    | identifier DOUBLE_COLON identifier '(' ')'
        { $$ = ast_static_method($1, $3, NULL); free($1); free($3); }
    | identifier DOUBLE_COLON identifier '(' expr_list ')'
        { $$ = ast_static_method($1, $3, $5); free($1); free($3); }
    | KW_COALESCE '(' expr_list ')'
        { $$ = ast_coalesce($3); }
    | KW_NULLIF '(' scalar_expr ',' scalar_expr ')'
        { $$ = ast_nullif($3, $5); }
    | KW_SUBSTRING '(' scalar_expr KW_FROM scalar_expr ')'
        { $$ = ast_substring($3, $5, NULL); }
    | KW_SUBSTRING '(' scalar_expr KW_FROM scalar_expr KW_FOR scalar_expr ')'
        { $$ = ast_substring($3, $5, $7); }
    /* SUBSTRING with SIMILAR: regex-based substring extraction */
    | KW_SUBSTRING '(' bit_expr KW_SIMILAR bit_expr KW_ESCAPE bit_expr ')'
        { AstList *args = ast_list_single($3); ast_list_append(args, $5); ast_list_append(args, $7); $$ = ast_func_call("SUBSTRING_SIMILAR", args); }
    | KW_TRIM '(' scalar_expr ')'
        { $$ = ast_trim(TRIM_BOTH, NULL, $3); }
    | KW_TRIM '(' KW_LEADING KW_FROM scalar_expr ')'
        { $$ = ast_trim(TRIM_LEADING, NULL, $5); }
    | KW_TRIM '(' KW_LEADING scalar_expr KW_FROM scalar_expr ')'
        { $$ = ast_trim(TRIM_LEADING, $4, $6); }
    | KW_TRIM '(' KW_TRAILING KW_FROM scalar_expr ')'
        { $$ = ast_trim(TRIM_TRAILING, NULL, $5); }
    | KW_TRIM '(' KW_TRAILING scalar_expr KW_FROM scalar_expr ')'
        { $$ = ast_trim(TRIM_TRAILING, $4, $6); }
    | KW_TRIM '(' KW_BOTH KW_FROM scalar_expr ')'
        { $$ = ast_trim(TRIM_BOTH, NULL, $5); }
    | KW_TRIM '(' KW_BOTH scalar_expr KW_FROM scalar_expr ')'
        { $$ = ast_trim(TRIM_BOTH, $4, $6); }
    | KW_TRIM '(' scalar_expr KW_FROM scalar_expr ')'
        { $$ = ast_trim(TRIM_BOTH, $3, $5); }
    | KW_POSITION '(' bit_expr KW_IN bit_expr ')'
        { $$ = ast_position($3, $5); }
    | KW_EXTRACT '(' datetime_field KW_FROM scalar_expr ')'
        { $$ = ast_extract($3, $5); }
    | KW_UPPER '(' scalar_expr ')'
        { $$ = ast_upper($3); }
    | KW_LOWER '(' scalar_expr ')'
        { $$ = ast_lower($3); }
    | KW_CHAR_LENGTH '(' scalar_expr ')'
        { $$ = ast_char_length($3); }
    | KW_OCTET_LENGTH '(' scalar_expr ')'
        { $$ = ast_octet_length($3); }
    | KW_BIT_LENGTH '(' scalar_expr ')'
        { $$ = ast_bit_length($3); }
    | KW_CARDINALITY '(' scalar_expr ')'
        { $$ = ast_cardinality($3); }
    | KW_MOD '(' scalar_expr ',' scalar_expr ')'
        { $$ = ast_mod_func($3, $5); }
    | KW_OVERLAY '(' scalar_expr KW_PLACING scalar_expr KW_FROM scalar_expr ')'
        { $$ = ast_overlay($3, $5, $7, NULL); }
    | KW_OVERLAY '(' scalar_expr KW_PLACING scalar_expr KW_FROM scalar_expr KW_FOR scalar_expr ')'
        { $$ = ast_overlay($3, $5, $7, $9); }
    /* CONVERT: character set conversion */
    | KW_CONVERT '(' scalar_expr KW_USING identifier ')'
        { $$ = ast_convert($3, $5); free($5); }
    /* TRANSLATE: character translation */
    | KW_TRANSLATE '(' scalar_expr KW_USING identifier ')'
        { $$ = ast_translate($3, $5); free($5); }
    /* DEREF: dereference reference value */
    | KW_DEREF '(' scalar_expr ')'
        { $$ = ast_deref($3); }
    | KW_CURRENT_DATE
        { $$ = ast_func_call("CURRENT_DATE", NULL); }
    | KW_CURRENT_TIME
        { $$ = ast_func_call("CURRENT_TIME", NULL); }
    | KW_CURRENT_TIMESTAMP
        { $$ = ast_func_call("CURRENT_TIMESTAMP", NULL); }
    | KW_LOCALTIME
        { $$ = ast_func_call("LOCALTIME", NULL); }
    | KW_LOCALTIMESTAMP
        { $$ = ast_func_call("LOCALTIMESTAMP", NULL); }
    | KW_CURRENT_USER
        { $$ = ast_func_call("CURRENT_USER", NULL); }
    | KW_SESSION_USER
        { $$ = ast_func_call("SESSION_USER", NULL); }
    | KW_SYSTEM_USER
        { $$ = ast_func_call("SYSTEM_USER", NULL); }
    | KW_USER
        { $$ = ast_func_call("USER", NULL); }
    | KW_CURRENT_PATH
        { $$ = ast_func_call("CURRENT_PATH", NULL); }
    | KW_CURRENT_ROLE
        { $$ = ast_func_call("CURRENT_ROLE", NULL); }
    | KW_ABS '(' scalar_expr ')'
        { $$ = ast_func_call("ABS", ast_list_single($3)); }
    | KW_GROUPING '(' scalar_expr ')'
        { $$ = ast_func_call("GROUPING", ast_list_single($3)); }
    /* TREAT expression - subtype treatment */
    | KW_TREAT '(' scalar_expr KW_AS qualified_name ')'
        { $$ = ast_treat($3, $5); }
    ;

datetime_field
    : KW_YEAR
        { $$ = INTV_YEAR; }
    | KW_MONTH
        { $$ = INTV_MONTH; }
    | KW_DAY
        { $$ = INTV_DAY; }
    | KW_HOUR
        { $$ = INTV_HOUR; }
    | KW_MINUTE
        { $$ = INTV_MINUTE; }
    | KW_SECOND
        { $$ = INTV_SECOND; }
    | KW_TIMEZONE_HOUR
        { $$ = INTV_TIMEZONE_HOUR; }
    | KW_TIMEZONE_MINUTE
        { $$ = INTV_TIMEZONE_MINUTE; }
    ;

aggregate_expr
    : aggregate_func '(' opt_all_distinct scalar_expr ')'
        { $$ = ast_aggregate($1, $3, $4); }
    | KW_COUNT '(' '*' ')'
        { $$ = ast_aggregate(AGG_COUNT_STAR, false, NULL); }
    | KW_COUNT '(' opt_all_distinct scalar_expr ')'
        { $$ = ast_aggregate(AGG_COUNT, $3, $4); }
    ;

aggregate_func
    : KW_SUM
        { $$ = AGG_SUM; }
    | KW_AVG
        { $$ = AGG_AVG; }
    | KW_MIN
        { $$ = AGG_MIN; }
    | KW_MAX
        { $$ = AGG_MAX; }
    | KW_EVERY
        { $$ = AGG_EVERY; }
    ;

/* ========== Window Functions ========== */

window_function
    : window_func_name '(' ')' filter_clause KW_OVER window_spec
        { $$ = ast_window_func($1, NULL, $4, $6); free($1); }
    | window_func_name '(' expr_list ')' filter_clause KW_OVER window_spec
        { $$ = ast_window_func($1, $3, $5, $7); free($1); }
    /* Aggregate with OVER becomes window aggregate */
    | aggregate_expr filter_clause KW_OVER window_spec
        { $$ = ast_window_func(NULL, ast_list_single($1), $2, $4); }
    ;

window_func_name
    : KW_ROW_NUMBER
        { $$ = strdup("ROW_NUMBER"); }
    | KW_RANK
        { $$ = strdup("RANK"); }
    | KW_DENSE_RANK
        { $$ = strdup("DENSE_RANK"); }
    | KW_PERCENT_RANK
        { $$ = strdup("PERCENT_RANK"); }
    | KW_CUME_DIST
        { $$ = strdup("CUME_DIST"); }
    | KW_NTILE
        { $$ = strdup("NTILE"); }
    | KW_LEAD
        { $$ = strdup("LEAD"); }
    | KW_LAG
        { $$ = strdup("LAG"); }
    | KW_FIRST_VALUE
        { $$ = strdup("FIRST_VALUE"); }
    | KW_LAST_VALUE
        { $$ = strdup("LAST_VALUE"); }
    | KW_NTH_VALUE
        { $$ = strdup("NTH_VALUE"); }
    ;

filter_clause
    : /* empty */
        { $$ = NULL; }
    | KW_FILTER '(' KW_WHERE scalar_expr ')'
        { $$ = $4; }
    ;

window_spec
    : identifier
        { $$ = ast_window_spec($1, NULL, NULL, NULL); free($1); }
    | '(' window_spec_details ')'
        { $$ = $2; }
    ;

window_spec_details
    : partition_clause order_by_clause_opt frame_clause
        { $$ = ast_window_spec(NULL, $1, $2, $3); }
    | order_by_clause_opt frame_clause
        { $$ = ast_window_spec(NULL, NULL, $1, $2); }
    ;

partition_clause
    : KW_PARTITION KW_BY expr_list
        { $$ = ast_partition_by($3); }
    ;

frame_clause
    : /* empty */
        { $$ = NULL; }
    | frame_units frame_start
        { $$ = ast_frame_clause($1, $2, NULL, NULL); }
    | frame_units KW_BETWEEN frame_bound KW_AND frame_bound frame_exclusion
        { $$ = ast_frame_clause($1, $3, $5, $6); }
    ;

frame_units
    : KW_ROWS
        { $$ = "ROWS"; }
    | KW_RANGE
        { $$ = "RANGE"; }
    | KW_GROUPS
        { $$ = "GROUPS"; }
    ;

frame_start
    : KW_UNBOUNDED KW_PRECEDING
        { $$ = ast_frame_bound("UNBOUNDED PRECEDING", NULL); }
    | scalar_expr KW_PRECEDING
        { $$ = ast_frame_bound("PRECEDING", $1); }
    | KW_CURRENT KW_ROW
        { $$ = ast_frame_bound("CURRENT ROW", NULL); }
    ;

frame_bound
    : frame_start
        { $$ = $1; }
    | KW_UNBOUNDED KW_FOLLOWING
        { $$ = ast_frame_bound("UNBOUNDED FOLLOWING", NULL); }
    | scalar_expr KW_FOLLOWING
        { $$ = ast_frame_bound("FOLLOWING", $1); }
    ;

frame_exclusion
    : /* empty */
        { $$ = NULL; }
    | KW_EXCLUDE KW_CURRENT KW_ROW
        { $$ = "EXCLUDE CURRENT ROW"; }
    | KW_EXCLUDE KW_GROUP
        { $$ = "EXCLUDE GROUP"; }
    | KW_EXCLUDE KW_TIES
        { $$ = "EXCLUDE TIES"; }
    | KW_EXCLUDE KW_NO KW_OTHERS
        { $$ = "EXCLUDE NO OTHERS"; }
    ;

/* Window definitions in SELECT */
window_def_list
    : window_def
        { $$ = ast_list_single($1); }
    | window_def_list ',' window_def
        { ast_list_append($1, $3); $$ = $1; }
    ;

window_def
    : identifier KW_AS '(' window_spec_details ')'
        { $$ = ast_window_def($1, $4); free($1); }
    ;

cast_expr
    : KW_CAST '(' scalar_expr KW_AS data_type ')'
        { $$ = ast_cast($3, $5); }
    ;

/* ========== CASE Expressions ========== */

case_expr
    : case_simple
        { $$ = $1; }
    | case_searched
        { $$ = $1; }
    ;

case_simple
    : KW_CASE scalar_expr when_clause_list KW_ELSE scalar_expr KW_END
        { $$ = ast_case_simple($2, $3, $5); }
    | KW_CASE scalar_expr when_clause_list KW_END
        { $$ = ast_case_simple($2, $3, NULL); }
    ;

case_searched
    : KW_CASE when_clause_list KW_ELSE scalar_expr KW_END
        { $$ = ast_case_searched($2, $4); }
    | KW_CASE when_clause_list KW_END
        { $$ = ast_case_searched($2, NULL); }
    ;

when_clause_list
    : when_clause
        { $$ = ast_list_single($1); }
    | when_clause_list when_clause
        { ast_list_append($1, $2); $$ = $1; }
    ;

when_clause
    : KW_WHEN scalar_expr KW_THEN scalar_expr
        { $$ = ast_when_clause($2, $4); }
    ;

/* ========== Data Types ========== */

data_type
    : char_type
        { $$ = ast_data_type($1, 0, 0, false, NULL); }
    | char_type '(' INTEGER_LITERAL ')'
        { $$ = ast_data_type($1, (int)$3, 0, false, NULL); }
    | numeric_type
        { $$ = ast_data_type($1, 0, 0, false, NULL); }
    | numeric_type '(' INTEGER_LITERAL ')'
        { $$ = ast_data_type($1, (int)$3, 0, false, NULL); }
    | numeric_type '(' INTEGER_LITERAL ',' INTEGER_LITERAL ')'
        { $$ = ast_data_type($1, (int)$3, (int)$5, false, NULL); }
    | datetime_type
        { $$ = ast_data_type($1, 0, 0, false, NULL); }
    | datetime_type KW_WITH KW_TIME KW_ZONE
        { $$ = ast_data_type($1, 0, 0, true, NULL); }
    | datetime_type KW_WITHOUT KW_TIME KW_ZONE
        { $$ = ast_data_type($1, 0, 0, false, NULL); }
    | KW_INTERVAL interval_qualifier
        { $$ = ast_data_type(DT_INTERVAL, 0, 0, false, $2); }
    | KW_BOOLEAN
        { $$ = ast_data_type(DT_BOOLEAN, 0, 0, false, NULL); }
    | KW_BLOB
        { $$ = ast_data_type(DT_BLOB, 0, 0, false, NULL); }
    | KW_BLOB '(' INTEGER_LITERAL ')'
        { $$ = ast_data_type(DT_BLOB, (int)$3, 0, false, NULL); }
    /* ROW type: ROW(field1 type1, field2 type2, ...) */
    | KW_ROW '(' row_field_list ')'
        { $$ = ast_row_type($3); }
    /* REF type: REF(type) [SCOPE table] */
    | KW_REF '(' identifier ')'
        { $$ = ast_ref_type($3, NULL); free($3); }
    | KW_REF '(' identifier ')' KW_SCOPE identifier
        { $$ = ast_ref_type($3, $6); free($3); free($6); }
    ;

/* Row field list for ROW type */
row_field_list
    : row_field
        { $$ = ast_list_single($1); }
    | row_field_list ',' row_field
        { ast_list_append($1, $3); $$ = $1; }
    ;

row_field
    : identifier data_type
        { $$ = ast_column_def($1, $2, NULL); free($1); }
    ;

/* cast_type: data_type or user-defined type (qualified_name) for CREATE CAST */
cast_type
    : data_type
        { $$ = $1; }
    | qualified_name
        { $$ = $1; }
    ;

char_type
    : KW_CHAR
        { $$ = DT_CHAR; }
    | KW_CHARACTER
        { $$ = DT_CHAR; }
    | KW_VARCHAR
        { $$ = DT_VARCHAR; }
    | KW_CHARACTER KW_VARYING
        { $$ = DT_VARCHAR; }
    | KW_CHAR KW_VARYING
        { $$ = DT_VARCHAR; }
    | KW_CLOB
        { $$ = DT_CLOB; }
    | KW_NCHAR
        { $$ = DT_NCHAR; }
    | KW_NATIONAL KW_CHAR
        { $$ = DT_NCHAR; }
    | KW_NATIONAL KW_CHARACTER
        { $$ = DT_NCHAR; }
    | KW_NCHAR KW_VARYING
        { $$ = DT_NVARCHAR; }
    | KW_NVARCHAR
        { $$ = DT_NVARCHAR; }
    | KW_NCLOB
        { $$ = DT_NCLOB; }
    ;

numeric_type
    : KW_SMALLINT
        { $$ = DT_SMALLINT; }
    | KW_INTEGER
        { $$ = DT_INTEGER; }
    | KW_INT
        { $$ = DT_INTEGER; }
    | KW_BIGINT
        { $$ = DT_BIGINT; }
    | KW_NUMERIC
        { $$ = DT_NUMERIC; }
    | KW_DECIMAL
        { $$ = DT_DECIMAL; }
    | KW_DEC
        { $$ = DT_DECIMAL; }
    | KW_FLOAT
        { $$ = DT_FLOAT; }
    | KW_REAL
        { $$ = DT_REAL; }
    | KW_DOUBLE KW_PRECISION
        { $$ = DT_DOUBLE; }
    ;

datetime_type
    : KW_DATE
        { $$ = DT_DATE; }
    | KW_TIME
        { $$ = DT_TIME; }
    | KW_TIMESTAMP
        { $$ = DT_TIMESTAMP; }
    ;

interval_qualifier
    : datetime_field KW_TO datetime_field
        { $$ = ast_interval_qual($1, $3, 0, 0); }
    | datetime_field
        { $$ = ast_interval_qual($1, $1, 0, 0); }
    ;

/* Type name list for IS OF predicate */
type_name_list
    : qualified_name
        { $$ = ast_list_single($1); }
    | type_name_list ',' qualified_name
        { ast_list_append($1, $3); $$ = $1; }
    ;

/* ========== DML Statements ========== */

insert_stmt
    : KW_INSERT KW_INTO table_name query_expr
        { $$ = ast_insert($3, NULL, $4); }
    | KW_INSERT KW_INTO table_name '(' identifier_list ')' query_expr
        { $$ = ast_insert($3, $5, $7); }
    | KW_INSERT KW_INTO table_name KW_DEFAULT KW_VALUES
        { $$ = ast_insert($3, NULL, ast_default_values()); }
    ;

update_stmt
    : KW_UPDATE table_name KW_SET set_clause_list where_clause
        { $$ = ast_update($2, $4, $5, NULL, false); }
    | KW_UPDATE table_name KW_SET set_clause_list KW_WHERE KW_CURRENT KW_OF identifier
        { $$ = ast_update($2, $4, NULL, $8, false); free($8); }
    | KW_UPDATE KW_ONLY '(' table_name ')' KW_SET set_clause_list where_clause
        { $$ = ast_update($4, $7, $8, NULL, true); }
    | KW_UPDATE KW_ONLY '(' table_name ')' KW_SET set_clause_list KW_WHERE KW_CURRENT KW_OF identifier
        { $$ = ast_update($4, $7, NULL, $11, true); free($11); }
    ;

set_clause_list
    : set_clause
        { $$ = ast_list_single($1); }
    | set_clause_list ',' set_clause
        { ast_list_append($1, $3); $$ = $1; }
    ;

set_clause
    : column_ref '=' scalar_expr
        { $$ = ast_set_clause($1, $3); }
    ;

delete_stmt
    : KW_DELETE KW_FROM table_name where_clause
        { $$ = ast_delete($3, $4, NULL, false); }
    | KW_DELETE KW_FROM table_name KW_WHERE KW_CURRENT KW_OF identifier
        { $$ = ast_delete($3, NULL, $7, false); free($7); }
    | KW_DELETE KW_FROM KW_ONLY '(' table_name ')' where_clause
        { $$ = ast_delete($5, $7, NULL, true); }
    | KW_DELETE KW_FROM KW_ONLY '(' table_name ')' KW_WHERE KW_CURRENT KW_OF identifier
        { $$ = ast_delete($5, NULL, $10, true); free($10); }
    ;

/* ========== DDL Statements ========== */

create_table_stmt
    : KW_CREATE KW_TABLE table_name '(' table_element_list ')'
        { $$ = ast_create_table($3, $5, false, false); }
    | KW_CREATE KW_TEMPORARY KW_TABLE table_name '(' table_element_list ')' on_commit_opt
        { $$ = ast_create_table($4, $6, true, false); }
    | KW_CREATE KW_LOCAL KW_TEMPORARY KW_TABLE table_name '(' table_element_list ')' on_commit_opt
        { $$ = ast_create_table($5, $7, true, false); }
    | KW_CREATE KW_GLOBAL KW_TEMPORARY KW_TABLE table_name '(' table_element_list ')' on_commit_opt
        { $$ = ast_create_table($5, $7, true, true); }
    ;

on_commit_opt
    : /* empty */
    | KW_ON KW_COMMIT KW_PRESERVE KW_ROWS
    | KW_ON KW_COMMIT KW_DELETE KW_ROWS
    ;

table_element_list
    : table_element
        { $$ = ast_list_single($1); }
    | table_element_list ',' table_element
        { ast_list_append($1, $3); $$ = $1; }
    ;

table_element
    : column_def
        { $$ = $1; }
    | table_constraint
        { $$ = $1; }
    ;

column_def
    : identifier data_type constraint_list
        { $$ = ast_column_def($1, $2, $3); free($1); }
    | identifier data_type
        { $$ = ast_column_def($1, $2, NULL); free($1); }
    ;

constraint_list
    : column_constraint
        { $$ = ast_list_single($1); }
    | constraint_list column_constraint
        { ast_list_append($1, $2); $$ = $1; }
    ;

column_constraint
    : KW_NOT KW_NULL
        { $$ = ast_not_null_constraint(); }
    | KW_NULL
        { $$ = ast_null_lit(); }
    /* PRIMARY KEY with deferrability (no NOT DEFERRABLE to avoid conflict with NOT NULL) */
    | KW_PRIMARY KW_KEY
        { $$ = ast_primary_key(NULL, NULL, DEFER_NOT_SPECIFIED); }
    | KW_PRIMARY KW_KEY KW_DEFERRABLE
        { $$ = ast_primary_key(NULL, NULL, DEFER_DEFERRABLE_IMMEDIATE); }
    | KW_PRIMARY KW_KEY KW_DEFERRABLE KW_INITIALLY KW_IMMEDIATE
        { $$ = ast_primary_key(NULL, NULL, DEFER_DEFERRABLE_IMMEDIATE); }
    | KW_PRIMARY KW_KEY KW_DEFERRABLE KW_INITIALLY KW_DEFERRED
        { $$ = ast_primary_key(NULL, NULL, DEFER_DEFERRABLE_DEFERRED); }
    /* UNIQUE with deferrability (no NOT DEFERRABLE to avoid conflict with NOT NULL) */
    | KW_UNIQUE
        { $$ = ast_unique_constraint(NULL, NULL, DEFER_NOT_SPECIFIED); }
    | KW_UNIQUE KW_DEFERRABLE
        { $$ = ast_unique_constraint(NULL, NULL, DEFER_DEFERRABLE_IMMEDIATE); }
    | KW_UNIQUE KW_DEFERRABLE KW_INITIALLY KW_IMMEDIATE
        { $$ = ast_unique_constraint(NULL, NULL, DEFER_DEFERRABLE_IMMEDIATE); }
    | KW_UNIQUE KW_DEFERRABLE KW_INITIALLY KW_DEFERRED
        { $$ = ast_unique_constraint(NULL, NULL, DEFER_DEFERRABLE_DEFERRED); }
    /* CHECK constraint - uses deferrability_clause since no conflict here */
    | KW_CHECK '(' scalar_expr ')' deferrability_clause
        { $$ = ast_check_constraint($3, NULL, $5); }
    | default_clause
        { $$ = $1; }
    /* REFERENCES - uses deferrability_clause since no conflict here */
    | references_clause deferrability_clause
        {
            $1->data.fk_constraint.deferrability = $2;
            $$ = $1;
        }
    | KW_CONSTRAINT identifier column_constraint
        { $$ = ast_table_constraint($2, $3); free($2); }
    ;

default_clause
    : KW_DEFAULT literal
        { $$ = ast_default_clause($2); }
    | KW_DEFAULT KW_NULL
        { $$ = ast_default_clause(ast_null_lit()); }
    | KW_DEFAULT KW_CURRENT_DATE
        { $$ = ast_default_clause(ast_func_call("CURRENT_DATE", NULL)); }
    | KW_DEFAULT KW_CURRENT_TIME
        { $$ = ast_default_clause(ast_func_call("CURRENT_TIME", NULL)); }
    | KW_DEFAULT KW_CURRENT_TIMESTAMP
        { $$ = ast_default_clause(ast_func_call("CURRENT_TIMESTAMP", NULL)); }
    | KW_DEFAULT KW_USER
        { $$ = ast_default_clause(ast_func_call("USER", NULL)); }
    | KW_DEFAULT KW_CURRENT_USER
        { $$ = ast_default_clause(ast_func_call("CURRENT_USER", NULL)); }
    ;

references_clause
    : KW_REFERENCES table_name
        { $$ = ast_references($2, NULL, MATCH_SIMPLE, REF_NO_ACTION, REF_NO_ACTION, DEFER_NOT_SPECIFIED); }
    | KW_REFERENCES table_name '(' identifier_list ')'
        { $$ = ast_references($2, $4, MATCH_SIMPLE, REF_NO_ACTION, REF_NO_ACTION, DEFER_NOT_SPECIFIED); }
    | KW_REFERENCES table_name '(' identifier_list ')' ref_actions
        { $$ = ast_references($2, $4, MATCH_SIMPLE, REF_NO_ACTION, REF_NO_ACTION, DEFER_NOT_SPECIFIED); }
    ;

ref_actions
    : ref_action_clause
    | ref_actions ref_action_clause
    ;

ref_action_clause
    : KW_ON KW_DELETE ref_action
    | KW_ON KW_UPDATE ref_action
    ;

ref_action
    : KW_CASCADE
        { $$ = REF_CASCADE; }
    | KW_RESTRICT
        { $$ = REF_RESTRICT; }
    | KW_SET KW_NULL
        { $$ = REF_SET_NULL; }
    | KW_SET KW_DEFAULT
        { $$ = REF_SET_DEFAULT; }
    | KW_NO KW_ACTION
        { $$ = REF_NO_ACTION; }
    ;

deferrability_clause
    : /* empty */ %prec EMPTY_CLAUSE_PREC
        { $$ = DEFER_NOT_SPECIFIED; }
    | KW_NOT KW_DEFERRABLE
        { $$ = DEFER_NOT_DEFERRABLE; }
    | KW_DEFERRABLE
        { $$ = DEFER_DEFERRABLE_IMMEDIATE; }
    | KW_DEFERRABLE KW_INITIALLY KW_IMMEDIATE
        { $$ = DEFER_DEFERRABLE_IMMEDIATE; }
    | KW_DEFERRABLE KW_INITIALLY KW_DEFERRED
        { $$ = DEFER_DEFERRABLE_DEFERRED; }
    ;

match_type
    : KW_MATCH KW_SIMPLE
        { $$ = MATCH_SIMPLE; }
    | KW_MATCH KW_PARTIAL
        { $$ = MATCH_PARTIAL; }
    | KW_MATCH KW_FULL
        { $$ = MATCH_FULL; }
    ;

table_constraint
    : KW_PRIMARY KW_KEY '(' identifier_list ')' deferrability_clause
        { $$ = ast_primary_key($4, NULL, $6); }
    | KW_UNIQUE '(' identifier_list ')' deferrability_clause
        { $$ = ast_unique_constraint($3, NULL, $5); }
    | KW_FOREIGN KW_KEY '(' identifier_list ')' KW_REFERENCES table_name deferrability_clause
        { $$ = ast_foreign_key($4, $7, NULL, MATCH_SIMPLE, REF_NO_ACTION, REF_NO_ACTION, NULL, $8); }
    | KW_FOREIGN KW_KEY '(' identifier_list ')' KW_REFERENCES table_name '(' identifier_list ')' deferrability_clause
        { $$ = ast_foreign_key($4, $7, $9, MATCH_SIMPLE, REF_NO_ACTION, REF_NO_ACTION, NULL, $11); }
    | KW_FOREIGN KW_KEY '(' identifier_list ')' KW_REFERENCES table_name '(' identifier_list ')' match_type deferrability_clause
        { $$ = ast_foreign_key($4, $7, $9, $11, REF_NO_ACTION, REF_NO_ACTION, NULL, $12); }
    | KW_FOREIGN KW_KEY '(' identifier_list ')' KW_REFERENCES table_name match_type deferrability_clause
        { $$ = ast_foreign_key($4, $7, NULL, $8, REF_NO_ACTION, REF_NO_ACTION, NULL, $9); }
    | KW_CHECK '(' scalar_expr ')' deferrability_clause
        { $$ = ast_check_constraint($3, NULL, $5); }
    | KW_CONSTRAINT identifier table_constraint
        { $$ = ast_table_constraint($2, $3); free($2); }
    ;

/* ========== ALTER TABLE ========== */

alter_table_stmt
    : KW_ALTER KW_TABLE table_name alter_action_list
        { $$ = ast_alter_table($3, $4); }
    ;

alter_action_list
    : alter_action
        { $$ = ast_list_single($1); }
    | alter_action_list ',' alter_action
        { ast_list_append($1, $3); $$ = $1; }
    ;

alter_action
    : KW_ADD KW_COLUMN column_def
        { $$ = ast_alter_action("ADD COLUMN", $3, NULL); }
    | KW_ADD table_constraint
        { $$ = ast_alter_action("ADD CONSTRAINT", $2, NULL); }
    | KW_DROP KW_COLUMN identifier drop_behavior_opt
        { $$ = ast_alter_action("DROP COLUMN", ast_ident($3), NULL); free($3); }
    | KW_DROP KW_CONSTRAINT identifier drop_behavior_opt
        { $$ = ast_alter_action("DROP CONSTRAINT", ast_ident($3), NULL); free($3); }
    | KW_ALTER KW_COLUMN identifier KW_SET KW_DEFAULT scalar_expr
        { $$ = ast_alter_action("SET DEFAULT", ast_ident($3), $6); free($3); }
    | KW_ALTER KW_COLUMN identifier KW_DROP KW_DEFAULT
        { $$ = ast_alter_action("DROP DEFAULT", ast_ident($3), NULL); free($3); }
    | KW_ALTER KW_COLUMN identifier KW_SET KW_NOT KW_NULL
        { $$ = ast_alter_action("SET NOT NULL", ast_ident($3), NULL); free($3); }
    | KW_ALTER KW_COLUMN identifier KW_DROP KW_NOT KW_NULL
        { $$ = ast_alter_action("DROP NOT NULL", ast_ident($3), NULL); free($3); }
    | KW_RENAME KW_COLUMN identifier KW_TO identifier
        { $$ = ast_alter_action("RENAME COLUMN", ast_ident($3), ast_ident($5)); free($3); free($5); }
    | KW_RENAME KW_TO identifier
        { $$ = ast_alter_action("RENAME TABLE", ast_ident($3), NULL); free($3); }
    ;

drop_behavior_opt
    : /* empty */
    | KW_CASCADE
    | KW_RESTRICT
    ;

/* ========== CREATE/DROP SCHEMA ========== */

create_schema_stmt
    : KW_CREATE KW_SCHEMA identifier
        { $$ = ast_create_schema($3, NULL); free($3); }
    | KW_CREATE KW_SCHEMA identifier KW_AUTHORIZATION identifier
        { $$ = ast_create_schema($3, $5); free($3); free($5); }
    | KW_CREATE KW_SCHEMA KW_AUTHORIZATION identifier
        { $$ = ast_create_schema(NULL, $4); free($4); }
    ;

/* ========== CREATE/ALTER/DROP DOMAIN ========== */

create_domain_stmt
    : KW_CREATE KW_DOMAIN identifier KW_AS data_type
        { $$ = ast_create_domain($3, $5, NULL, NULL); free($3); }
    | KW_CREATE KW_DOMAIN identifier KW_AS data_type KW_DEFAULT scalar_expr
        { $$ = ast_create_domain($3, $5, $7, NULL); free($3); }
    | KW_CREATE KW_DOMAIN identifier KW_AS data_type KW_CHECK '(' scalar_expr ')'
        { $$ = ast_create_domain($3, $5, NULL, $8); free($3); }
    | KW_CREATE KW_DOMAIN identifier KW_AS data_type KW_DEFAULT scalar_expr KW_CHECK '(' scalar_expr ')'
        { $$ = ast_create_domain($3, $5, $7, $10); free($3); }
    ;

alter_domain_stmt
    : KW_ALTER KW_DOMAIN identifier KW_SET KW_DEFAULT scalar_expr
        { $$ = ast_alter_domain($3, "SET DEFAULT", $6); free($3); }
    | KW_ALTER KW_DOMAIN identifier KW_DROP KW_DEFAULT
        { $$ = ast_alter_domain($3, "DROP DEFAULT", NULL); free($3); }
    | KW_ALTER KW_DOMAIN identifier KW_ADD KW_CHECK '(' scalar_expr ')'
        { $$ = ast_alter_domain($3, "ADD CHECK", $7); free($3); }
    | KW_ALTER KW_DOMAIN identifier KW_DROP KW_CONSTRAINT identifier
        { $$ = ast_alter_domain($3, "DROP CONSTRAINT", ast_ident($6)); free($3); free($6); }
    ;

/* ========== Character Set, Collation, Translation (SQL:1999) ========== */

create_charset_stmt
    : KW_CREATE KW_CHARACTER KW_SET identifier KW_AS KW_GET identifier
        { $$ = ast_create_charset($4, $7, NULL); free($4); free($7); }
    | KW_CREATE KW_CHARACTER KW_SET identifier KW_AS KW_GET identifier KW_COLLATE identifier
        { $$ = ast_create_charset($4, $7, $9); free($4); free($7); free($9); }
    ;

drop_charset_stmt
    : KW_DROP KW_CHARACTER KW_SET identifier
        { $$ = ast_drop_charset($4, false); free($4); }
    | KW_DROP KW_CHARACTER KW_SET identifier KW_CASCADE
        { $$ = ast_drop_charset($4, true); free($4); }
    | KW_DROP KW_CHARACTER KW_SET identifier KW_RESTRICT
        { $$ = ast_drop_charset($4, false); free($4); }
    ;

create_collation_stmt
    : KW_CREATE KW_COLLATION identifier KW_FOR identifier KW_FROM identifier
        { $$ = ast_create_collation($3, $5, $7, false); free($3); free($5); free($7); }
    | KW_CREATE KW_COLLATION identifier KW_FOR identifier KW_FROM identifier KW_PAD KW_SPACE
        { $$ = ast_create_collation($3, $5, $7, true); free($3); free($5); free($7); }
    | KW_CREATE KW_COLLATION identifier KW_FOR identifier KW_FROM identifier KW_NO KW_PAD
        { $$ = ast_create_collation($3, $5, $7, false); free($3); free($5); free($7); }
    ;

drop_collation_stmt
    : KW_DROP KW_COLLATION identifier
        { $$ = ast_drop_collation($3, false); free($3); }
    | KW_DROP KW_COLLATION identifier KW_CASCADE
        { $$ = ast_drop_collation($3, true); free($3); }
    | KW_DROP KW_COLLATION identifier KW_RESTRICT
        { $$ = ast_drop_collation($3, false); free($3); }
    ;

create_translation_stmt
    : KW_CREATE KW_TRANSLATION identifier KW_FOR identifier KW_TO identifier KW_FROM identifier
        { $$ = ast_create_translation($3, $5, $7, $9); free($3); free($5); free($7); free($9); }
    ;

drop_translation_stmt
    : KW_DROP KW_TRANSLATION identifier
        { $$ = ast_drop_translation($3, false); free($3); }
    | KW_DROP KW_TRANSLATION identifier KW_CASCADE
        { $$ = ast_drop_translation($3, true); free($3); }
    | KW_DROP KW_TRANSLATION identifier KW_RESTRICT
        { $$ = ast_drop_translation($3, false); free($3); }
    ;

/* ========== TRANSFORM (SQL:1999) ========== */

create_transform_stmt
    : KW_CREATE KW_TRANSFORM KW_FOR qualified_name transform_group_list
        { $$ = ast_create_transform($4, $5); }
    | KW_CREATE KW_TRANSFORMS KW_FOR qualified_name transform_group_list
        { $$ = ast_create_transform($4, $5); }
    ;

transform_group_list
    : transform_group
        { $$ = ast_list_single($1); }
    | transform_group_list transform_group
        { ast_list_append($1, $2); $$ = $1; }
    ;

transform_group
    : identifier '(' transform_element_list ')'
        { $$ = ast_transform_group($1, $3); free($1); }
    ;

transform_element_list
    : transform_element
        { $$ = ast_list_single($1); }
    | transform_element_list ',' transform_element
        { ast_list_append($1, $3); $$ = $1; }
    ;

transform_element
    : KW_TO KW_SQL KW_WITH specific_routine_designator
        { $$ = ast_transform_element(true, $4); }
    | KW_FROM KW_SQL KW_WITH specific_routine_designator
        { $$ = ast_transform_element(false, $4); }
    ;

specific_routine_designator
    : KW_SPECIFIC KW_ROUTINE qualified_name
        { $$ = $3; }
    | KW_SPECIFIC KW_FUNCTION qualified_name
        { $$ = $3; }
    | KW_SPECIFIC KW_PROCEDURE qualified_name
        { $$ = $3; }
    | qualified_name
        { $$ = $1; }
    ;

drop_transform_stmt
    : KW_DROP KW_TRANSFORM KW_ALL KW_FOR qualified_name
        { $$ = ast_drop_transform(true, NULL, $5, false); }
    | KW_DROP KW_TRANSFORMS KW_ALL KW_FOR qualified_name
        { $$ = ast_drop_transform(true, NULL, $5, false); }
    | KW_DROP KW_TRANSFORM KW_ALL KW_FOR qualified_name KW_CASCADE
        { $$ = ast_drop_transform(true, NULL, $5, true); }
    | KW_DROP KW_TRANSFORMS KW_ALL KW_FOR qualified_name KW_CASCADE
        { $$ = ast_drop_transform(true, NULL, $5, true); }
    | KW_DROP KW_TRANSFORM KW_ALL KW_FOR qualified_name KW_RESTRICT
        { $$ = ast_drop_transform(true, NULL, $5, false); }
    | KW_DROP KW_TRANSFORMS KW_ALL KW_FOR qualified_name KW_RESTRICT
        { $$ = ast_drop_transform(true, NULL, $5, false); }
    | KW_DROP KW_TRANSFORM identifier KW_FOR qualified_name
        { $$ = ast_drop_transform(false, $3, $5, false); free($3); }
    | KW_DROP KW_TRANSFORMS identifier KW_FOR qualified_name
        { $$ = ast_drop_transform(false, $3, $5, false); free($3); }
    | KW_DROP KW_TRANSFORM identifier KW_FOR qualified_name KW_CASCADE
        { $$ = ast_drop_transform(false, $3, $5, true); free($3); }
    | KW_DROP KW_TRANSFORMS identifier KW_FOR qualified_name KW_CASCADE
        { $$ = ast_drop_transform(false, $3, $5, true); free($3); }
    | KW_DROP KW_TRANSFORM identifier KW_FOR qualified_name KW_RESTRICT
        { $$ = ast_drop_transform(false, $3, $5, false); free($3); }
    | KW_DROP KW_TRANSFORMS identifier KW_FOR qualified_name KW_RESTRICT
        { $$ = ast_drop_transform(false, $3, $5, false); free($3); }
    ;

/* ========== MODULE (SQL:1999) ========== */

create_module_stmt
    : KW_CREATE KW_MODULE qualified_name module_contents KW_END KW_MODULE
        { $$ = ast_create_module($3->data.qualified_name.parts->items[0]->data.ident.name, NULL, NULL, NULL, $4); }
    | KW_CREATE KW_MODULE qualified_name KW_NAMES KW_ARE identifier module_contents KW_END KW_MODULE
        { $$ = ast_create_module($3->data.qualified_name.parts->items[0]->data.ident.name, $6, NULL, NULL, $7); free($6); }
    | KW_CREATE KW_MODULE qualified_name KW_SCHEMA identifier module_contents KW_END KW_MODULE
        { $$ = ast_create_module($3->data.qualified_name.parts->items[0]->data.ident.name, NULL, $5, NULL, $6); free($5); }
    | KW_CREATE KW_MODULE qualified_name KW_NAMES KW_ARE identifier KW_SCHEMA identifier module_contents KW_END KW_MODULE
        { $$ = ast_create_module($3->data.qualified_name.parts->items[0]->data.ident.name, $6, $8, NULL, $9); free($6); free($8); }
    ;

module_contents
    : module_routine_list
        { $$ = $1; }
    | /* empty */
        { $$ = NULL; }
    ;

module_routine_list
    : module_routine
        { $$ = ast_list_single($1); }
    | module_routine_list module_routine
        { ast_list_append($1, $2); $$ = $1; }
    ;

module_routine
    : create_procedure_stmt ';'
        { $$ = $1; }
    | create_function_stmt ';'
        { $$ = $1; }
    ;

drop_module_stmt
    : KW_DROP KW_MODULE qualified_name
        { $$ = ast_drop_module($3->data.qualified_name.parts->items[0]->data.ident.name, false); }
    | KW_DROP KW_MODULE qualified_name KW_CASCADE
        { $$ = ast_drop_module($3->data.qualified_name.parts->items[0]->data.ident.name, true); }
    | KW_DROP KW_MODULE qualified_name KW_RESTRICT
        { $$ = ast_drop_module($3->data.qualified_name.parts->items[0]->data.ident.name, false); }
    ;

/* ========== LOCATOR STATEMENTS (SQL:1999) ========== */

free_locator_stmt
    : KW_FREE KW_LOCATOR locator_ref_list
        { $$ = ast_free_locator($3); }
    ;

hold_locator_stmt
    : KW_HOLD KW_LOCATOR locator_ref_list
        { $$ = ast_hold_locator($3); }
    ;

locator_ref_list
    : identifier
        { $$ = ast_list_single(ast_ident($1)); free($1); }
    | locator_ref_list ',' identifier
        { ast_list_append($1, ast_ident($3)); free($3); $$ = $1; }
    ;

/* ========== ALTER ROUTINE (SQL:1999) ========== */

alter_routine_stmt
    : KW_ALTER KW_ROUTINE identifier routine_characteristics
        { $$ = ast_alter_routine($3, $4, false); free($3); }
    | KW_ALTER KW_ROUTINE identifier routine_characteristics KW_RESTRICT
        { $$ = ast_alter_routine($3, $4, true); free($3); }
    | KW_ALTER KW_PROCEDURE identifier routine_characteristics
        { $$ = ast_alter_routine($3, $4, false); free($3); }
    | KW_ALTER KW_PROCEDURE identifier routine_characteristics KW_RESTRICT
        { $$ = ast_alter_routine($3, $4, true); free($3); }
    | KW_ALTER KW_FUNCTION identifier routine_characteristics
        { $$ = ast_alter_routine($3, $4, false); free($3); }
    | KW_ALTER KW_FUNCTION identifier routine_characteristics KW_RESTRICT
        { $$ = ast_alter_routine($3, $4, true); free($3); }
    ;

/* ========== User-Defined Ordering (SQL:1999) ========== */

create_ordering_stmt
    : KW_CREATE KW_ORDERING KW_FOR identifier KW_ORDER KW_FULL KW_BY KW_RELATIVE KW_WITH identifier
        { $$ = ast_create_ordering($4, "FULL", "RELATIVE", $10); free($4); free($10); }
    | KW_CREATE KW_ORDERING KW_FOR identifier KW_ORDER KW_FULL KW_BY KW_MAP KW_WITH identifier
        { $$ = ast_create_ordering($4, "FULL", "MAP", $10); free($4); free($10); }
    | KW_CREATE KW_ORDERING KW_FOR identifier KW_ORDER KW_FULL KW_BY KW_STATE identifier
        { $$ = ast_create_ordering($4, "FULL", "STATE", $9); free($4); free($9); }
    | KW_CREATE KW_ORDERING KW_FOR identifier KW_EQUALS KW_ONLY KW_BY KW_STATE identifier
        { $$ = ast_create_ordering($4, "EQUALS", "STATE", $9); free($4); free($9); }
    ;

drop_ordering_stmt
    : KW_DROP KW_ORDERING KW_FOR identifier
        { $$ = ast_drop_ordering($4, false); free($4); }
    | KW_DROP KW_ORDERING KW_FOR identifier KW_CASCADE
        { $$ = ast_drop_ordering($4, true); free($4); }
    | KW_DROP KW_ORDERING KW_FOR identifier KW_RESTRICT
        { $$ = ast_drop_ordering($4, false); free($4); }
    ;

/* ========== User-Defined Types (SQL:1999) ========== */

create_type_stmt
    : KW_CREATE KW_TYPE qualified_name KW_AS '(' attribute_def_list ')'
        { $$ = ast_create_type($3, NULL, $6, true, true); }
    | KW_CREATE KW_TYPE qualified_name KW_AS '(' attribute_def_list ')' KW_FINAL
        { $$ = ast_create_type($3, NULL, $6, true, true); }
    | KW_CREATE KW_TYPE qualified_name KW_AS '(' attribute_def_list ')' KW_NOT KW_FINAL
        { $$ = ast_create_type($3, NULL, $6, true, false); }
    | KW_CREATE KW_TYPE qualified_name KW_AS '(' attribute_def_list ')' KW_NOT KW_INSTANTIABLE
        { $$ = ast_create_type($3, NULL, $6, false, true); }
    | KW_CREATE KW_TYPE qualified_name KW_AS '(' attribute_def_list ')' KW_NOT KW_INSTANTIABLE KW_FINAL
        { $$ = ast_create_type($3, NULL, $6, false, true); }
    | KW_CREATE KW_TYPE qualified_name KW_AS '(' attribute_def_list ')' KW_NOT KW_INSTANTIABLE KW_NOT KW_FINAL
        { $$ = ast_create_type($3, NULL, $6, false, false); }
    | KW_CREATE KW_TYPE qualified_name KW_UNDER qualified_name KW_AS '(' attribute_def_list ')'
        { $$ = ast_create_type($3, $5, $8, true, true); }
    | KW_CREATE KW_TYPE qualified_name KW_UNDER qualified_name KW_AS '(' attribute_def_list ')' KW_FINAL
        { $$ = ast_create_type($3, $5, $8, true, true); }
    | KW_CREATE KW_TYPE qualified_name KW_UNDER qualified_name KW_AS '(' attribute_def_list ')' KW_NOT KW_FINAL
        { $$ = ast_create_type($3, $5, $8, true, false); }
    ;

attribute_def_list
    : attribute_def
        { $$ = ast_list_single($1); }
    | attribute_def_list ',' attribute_def
        { ast_list_append($1, $3); $$ = $1; }
    ;

attribute_def
    : identifier data_type
        { $$ = ast_attribute_def($1, $2); free($1); }
    ;

alter_type_stmt
    : KW_ALTER KW_TYPE qualified_name KW_ADD KW_ATTRIBUTE attribute_def
        { $$ = ast_alter_type_add($3, $6); }
    | KW_ALTER KW_TYPE qualified_name KW_DROP KW_ATTRIBUTE identifier
        { $$ = ast_alter_type_drop($3, $6, false); free($6); }
    | KW_ALTER KW_TYPE qualified_name KW_DROP KW_ATTRIBUTE identifier KW_CASCADE
        { $$ = ast_alter_type_drop($3, $6, true); free($6); }
    | KW_ALTER KW_TYPE qualified_name KW_DROP KW_ATTRIBUTE identifier KW_RESTRICT
        { $$ = ast_alter_type_drop($3, $6, false); free($6); }
    ;

create_cast_stmt
    : KW_CREATE KW_CAST '(' cast_type KW_AS cast_type ')' KW_WITH KW_FUNCTION qualified_name
        { $$ = ast_create_cast($4, $6, $10, false); }
    | KW_CREATE KW_CAST '(' cast_type KW_AS cast_type ')' KW_WITH KW_FUNCTION qualified_name KW_AS KW_ASSIGNMENT
        { $$ = ast_create_cast($4, $6, $10, true); }
    | KW_CREATE KW_CAST '(' cast_type KW_AS cast_type ')' KW_WITHOUT KW_FUNCTION
        { $$ = ast_create_cast($4, $6, NULL, false); }
    | KW_CREATE KW_CAST '(' cast_type KW_AS cast_type ')' KW_WITHOUT KW_FUNCTION KW_AS KW_ASSIGNMENT
        { $$ = ast_create_cast($4, $6, NULL, true); }
    ;

drop_cast_stmt
    : KW_DROP KW_CAST '(' cast_type KW_AS cast_type ')'
        { $$ = ast_drop_cast($4, $6, false); }
    | KW_DROP KW_CAST '(' cast_type KW_AS cast_type ')' KW_CASCADE
        { $$ = ast_drop_cast($4, $6, true); }
    | KW_DROP KW_CAST '(' cast_type KW_AS cast_type ')' KW_RESTRICT
        { $$ = ast_drop_cast($4, $6, false); }
    ;

create_assertion_stmt
    : KW_CREATE KW_ASSERTION qualified_name KW_CHECK '(' scalar_expr ')'
        { $$ = ast_create_assertion($3, $6); }
    ;

get_diagnostics_stmt
    : KW_GET KW_DIAGNOSTICS diagnostics_item_list
        { $$ = ast_get_diagnostics(false, NULL, $3); }
    | KW_GET KW_DIAGNOSTICS KW_EXCEPTION INTEGER_LITERAL diagnostics_item_list
        { $$ = ast_get_diagnostics(true, ast_int_lit($4), $5); }
    ;

diagnostics_item_list
    : diagnostics_item
        { $$ = ast_list_single($1); }
    | diagnostics_item_list ',' diagnostics_item
        { ast_list_append($1, $3); $$ = $1; }
    ;

diagnostics_item
    : identifier '=' diagnostics_item_name
        { $$ = ast_diagnostics_item($1, $3); free($1); free($3); }
    ;

/* Diagnostics item names - includes identifiers and some keywords */
diagnostics_item_name
    : identifier
        { $$ = $1; }
    | KW_SQLSTATE
        { $$ = strdup("SQLSTATE"); }
    ;

create_view_stmt
    : KW_CREATE KW_VIEW table_name opt_column_list KW_AS query_expr
        { $$ = ast_create_view($3, $4, $6, false, false); }
    | KW_CREATE KW_VIEW table_name opt_column_list KW_AS query_expr KW_WITH KW_CHECK KW_OPTION
        { $$ = ast_create_view($3, $4, $6, true, false); }
    | KW_CREATE KW_VIEW table_name opt_column_list KW_AS query_expr KW_WITH KW_LOCAL KW_CHECK KW_OPTION
        { $$ = ast_create_view($3, $4, $6, true, false); }
    | KW_CREATE KW_VIEW table_name opt_column_list KW_AS query_expr KW_WITH KW_CASCADED KW_CHECK KW_OPTION
        { $$ = ast_create_view($3, $4, $6, true, false); }
    | KW_CREATE KW_RECURSIVE KW_VIEW table_name opt_column_list KW_AS query_expr
        { $$ = ast_create_view($4, $5, $7, false, true); }
    ;

drop_stmt
    : KW_DROP KW_TABLE table_name opt_cascade
        { $$ = ast_drop_table($3, false, $4); }
    | KW_DROP KW_TABLE KW_IF KW_EXISTS table_name opt_cascade
        { $$ = ast_drop_table($5, true, $6); }
    | KW_DROP KW_VIEW table_name opt_cascade
        { $$ = ast_drop_view($3, false, $4); }
    | KW_DROP KW_VIEW KW_IF KW_EXISTS table_name opt_cascade
        { $$ = ast_drop_view($5, true, $6); }
    | KW_DROP KW_INDEX identifier
        { $$ = ast_drop_index($3, false); free($3); }
    | KW_DROP KW_SCHEMA identifier opt_cascade
        { $$ = ast_drop_schema($3, $4); free($3); }
    | KW_DROP KW_DOMAIN identifier opt_cascade
        { $$ = ast_drop_domain($3, $4); free($3); }
    | KW_DROP KW_TYPE qualified_name opt_cascade
        { $$ = ast_drop_type($3, $4); }
    | KW_DROP KW_ASSERTION qualified_name opt_cascade
        { $$ = ast_drop_assertion($3, $4); }
    ;

opt_cascade
    : KW_CASCADE
        { $$ = true; }
    | KW_RESTRICT
        { $$ = false; }
    | /* empty */
        { $$ = false; }
    ;

/* ========== Transaction Statements ========== */

commit_stmt
    : KW_COMMIT
        { $$ = ast_commit(false); }
    | KW_COMMIT KW_WORK
        { $$ = ast_commit(false); }
    | KW_COMMIT KW_AND KW_CHAIN
        { $$ = ast_commit(true); }
    | KW_COMMIT KW_WORK KW_AND KW_CHAIN
        { $$ = ast_commit(true); }
    | KW_COMMIT KW_AND KW_NO KW_CHAIN
        { $$ = ast_commit(false); }
    ;

rollback_stmt
    : KW_ROLLBACK
        { $$ = ast_rollback(false, NULL); }
    | KW_ROLLBACK KW_WORK
        { $$ = ast_rollback(false, NULL); }
    | KW_ROLLBACK KW_TO KW_SAVEPOINT identifier
        { $$ = ast_rollback(false, $4); free($4); }
    | KW_ROLLBACK KW_WORK KW_TO KW_SAVEPOINT identifier
        { $$ = ast_rollback(false, $5); free($5); }
    | KW_ROLLBACK KW_AND KW_CHAIN
        { $$ = ast_rollback(true, NULL); }
    ;

savepoint_stmt
    : KW_SAVEPOINT identifier
        { $$ = ast_savepoint($2); free($2); }
    | KW_RELEASE KW_SAVEPOINT identifier
        { $$ = ast_release_savepoint($3); free($3); }
    | KW_START KW_TRANSACTION
        { $$ = ast_start_transaction(); }
    | KW_START KW_TRANSACTION isolation_level
        { $$ = ast_set_transaction(false, true, $3, false, TX_READ_WRITE, NULL); }
    | KW_START KW_TRANSACTION tx_access_mode
        { $$ = ast_set_transaction(false, false, ISO_READ_COMMITTED, true, $3, NULL); }
    | KW_START KW_TRANSACTION isolation_level ',' tx_access_mode
        { $$ = ast_set_transaction(false, true, $3, true, $5, NULL); }
    | KW_START KW_TRANSACTION tx_access_mode ',' isolation_level
        { $$ = ast_set_transaction(false, true, $5, true, $3, NULL); }
    /* SET [LOCAL] TRANSACTION */
    | KW_SET KW_TRANSACTION isolation_level
        { $$ = ast_set_transaction(false, true, $3, false, TX_READ_WRITE, NULL); }
    | KW_SET KW_LOCAL KW_TRANSACTION isolation_level
        { $$ = ast_set_transaction(true, true, $4, false, TX_READ_WRITE, NULL); }
    | KW_SET KW_TRANSACTION tx_access_mode
        { $$ = ast_set_transaction(false, false, ISO_READ_COMMITTED, true, $3, NULL); }
    | KW_SET KW_LOCAL KW_TRANSACTION tx_access_mode
        { $$ = ast_set_transaction(true, false, ISO_READ_COMMITTED, true, $4, NULL); }
    | KW_SET KW_TRANSACTION isolation_level ',' tx_access_mode
        { $$ = ast_set_transaction(false, true, $3, true, $5, NULL); }
    | KW_SET KW_LOCAL KW_TRANSACTION isolation_level ',' tx_access_mode
        { $$ = ast_set_transaction(true, true, $4, true, $6, NULL); }
    | KW_SET KW_TRANSACTION tx_access_mode ',' isolation_level
        { $$ = ast_set_transaction(false, true, $5, true, $3, NULL); }
    | KW_SET KW_LOCAL KW_TRANSACTION tx_access_mode ',' isolation_level
        { $$ = ast_set_transaction(true, true, $6, true, $4, NULL); }
    | KW_SET KW_TRANSACTION KW_DIAGNOSTICS KW_SIZE scalar_expr
        { $$ = ast_set_transaction(false, false, ISO_READ_COMMITTED, false, TX_READ_WRITE, $5); }
    | KW_SET KW_LOCAL KW_TRANSACTION KW_DIAGNOSTICS KW_SIZE scalar_expr
        { $$ = ast_set_transaction(true, false, ISO_READ_COMMITTED, false, TX_READ_WRITE, $6); }
    ;

isolation_level
    : KW_ISOLATION KW_LEVEL KW_READ KW_UNCOMMITTED
        { $$ = ISO_READ_UNCOMMITTED; }
    | KW_ISOLATION KW_LEVEL KW_READ KW_COMMITTED
        { $$ = ISO_READ_COMMITTED; }
    | KW_ISOLATION KW_LEVEL KW_REPEATABLE KW_READ
        { $$ = ISO_REPEATABLE_READ; }
    | KW_ISOLATION KW_LEVEL KW_SERIALIZABLE
        { $$ = ISO_SERIALIZABLE; }
    ;

tx_access_mode
    : KW_READ KW_ONLY
        { $$ = TX_READ_ONLY; }
    | KW_READ KW_WRITE
        { $$ = TX_READ_WRITE; }
    ;

/* ========== Session Statements ========== */

set_schema_stmt
    : KW_SET KW_SCHEMA STRING_LITERAL
        { $$ = ast_set_schema($3); free($3); }
    | KW_SET KW_SCHEMA identifier
        { $$ = ast_set_schema($3); free($3); }
    ;

set_catalog_stmt
    : KW_SET KW_CATALOG STRING_LITERAL
        { $$ = ast_set_catalog($3); free($3); }
    | KW_SET KW_CATALOG identifier
        { $$ = ast_set_catalog($3); free($3); }
    ;

set_role_stmt
    : KW_SET KW_ROLE identifier
        { $$ = ast_set_role($3, false); free($3); }
    | KW_SET KW_ROLE KW_NONE
        { $$ = ast_set_role(NULL, true); }
    ;

set_time_zone_stmt
    : KW_SET KW_TIME KW_ZONE KW_LOCAL
        { $$ = ast_set_time_zone(NULL, true); }
    | KW_SET KW_TIME KW_ZONE scalar_expr
        { $$ = ast_set_time_zone($4, false); }
    ;

set_names_stmt
    : KW_SET KW_NAMES STRING_LITERAL
        { $$ = ast_set_names($3); free($3); }
    | KW_SET KW_NAMES identifier
        { $$ = ast_set_names($3); free($3); }
    ;

set_path_stmt
    : KW_SET KW_PATH STRING_LITERAL
        { $$ = ast_set_path($3); free($3); }
    | KW_SET KW_PATH identifier
        { $$ = ast_set_path($3); free($3); }
    ;

set_session_auth_stmt
    : KW_SET KW_SESSION KW_AUTHORIZATION STRING_LITERAL
        { $$ = ast_set_session_authorization($4); free($4); }
    | KW_SET KW_SESSION KW_AUTHORIZATION identifier
        { $$ = ast_set_session_authorization($4); free($4); }
    ;

set_constraints_stmt
    : KW_SET KW_CONSTRAINTS KW_ALL KW_DEFERRED
        { $$ = ast_set_constraints(NULL, true, true); }
    | KW_SET KW_CONSTRAINTS KW_ALL KW_IMMEDIATE
        { $$ = ast_set_constraints(NULL, true, false); }
    | KW_SET KW_CONSTRAINTS constraint_name_list KW_DEFERRED
        { $$ = ast_set_constraints($3, false, true); }
    | KW_SET KW_CONSTRAINTS constraint_name_list KW_IMMEDIATE
        { $$ = ast_set_constraints($3, false, false); }
    ;

constraint_name_list
    : identifier
        { $$ = ast_list_single(ast_ident($1)); free($1); }
    | constraint_name_list ',' identifier
        { ast_list_append($1, ast_ident($3)); free($3); $$ = $1; }
    ;

/* ========== Connection Statements ========== */

connect_stmt
    : KW_CONNECT KW_TO KW_DEFAULT
        { $$ = ast_connect(NULL, NULL, NULL, true); }
    | KW_CONNECT KW_TO identifier
        { $$ = ast_connect($3, NULL, NULL, false); free($3); }
    | KW_CONNECT KW_TO STRING_LITERAL
        { $$ = ast_connect($3, NULL, NULL, false); free($3); }
    | KW_CONNECT KW_TO identifier KW_AS identifier
        { $$ = ast_connect($3, $5, NULL, false); free($3); free($5); }
    | KW_CONNECT KW_TO STRING_LITERAL KW_AS identifier
        { $$ = ast_connect($3, $5, NULL, false); free($3); free($5); }
    | KW_CONNECT KW_TO identifier KW_USER identifier
        { $$ = ast_connect($3, NULL, $5, false); free($3); free($5); }
    | KW_CONNECT KW_TO STRING_LITERAL KW_USER identifier
        { $$ = ast_connect($3, NULL, $5, false); free($3); free($5); }
    | KW_CONNECT KW_TO identifier KW_AS identifier KW_USER identifier
        { $$ = ast_connect($3, $5, $7, false); free($3); free($5); free($7); }
    | KW_CONNECT KW_TO STRING_LITERAL KW_AS identifier KW_USER identifier
        { $$ = ast_connect($3, $5, $7, false); free($3); free($5); free($7); }
    ;

disconnect_stmt
    : KW_DISCONNECT KW_ALL
        { $$ = ast_disconnect(NULL, true, false, false); }
    | KW_DISCONNECT KW_CURRENT
        { $$ = ast_disconnect(NULL, false, true, false); }
    | KW_DISCONNECT KW_DEFAULT
        { $$ = ast_disconnect(NULL, false, false, true); }
    | KW_DISCONNECT identifier
        { $$ = ast_disconnect($2, false, false, false); free($2); }
    ;

set_connection_stmt
    : KW_SET KW_CONNECTION KW_DEFAULT
        { $$ = ast_set_connection(NULL, true); }
    | KW_SET KW_CONNECTION identifier
        { $$ = ast_set_connection($3, false); free($3); }
    ;

/* ========== PSM FOR and CASE Statements ========== */

for_stmt
    : KW_FOR identifier KW_AS query_expr KW_DO stmt_list KW_END KW_FOR
        { $$ = ast_for_stmt(NULL, $2, NULL, false, false, $4, ast_stmt_list($6)); free($2); }
    | identifier ':' KW_FOR identifier KW_AS query_expr KW_DO stmt_list KW_END KW_FOR identifier
        { $$ = ast_for_stmt($1, $4, NULL, false, false, $6, ast_stmt_list($8)); free($1); free($4); free($11); }
    | KW_FOR identifier KW_AS identifier KW_CURSOR KW_FOR query_expr KW_DO stmt_list KW_END KW_FOR
        { $$ = ast_for_stmt(NULL, $2, $4, false, false, $7, ast_stmt_list($9)); free($2); free($4); }
    | identifier ':' KW_FOR identifier KW_AS identifier KW_CURSOR KW_FOR query_expr KW_DO stmt_list KW_END KW_FOR identifier
        { $$ = ast_for_stmt($1, $4, $6, false, false, $9, ast_stmt_list($11)); free($1); free($4); free($6); free($14); }
    | KW_FOR identifier KW_AS identifier KW_INSENSITIVE KW_CURSOR KW_FOR query_expr KW_DO stmt_list KW_END KW_FOR
        { $$ = ast_for_stmt(NULL, $2, $4, true, false, $8, ast_stmt_list($10)); free($2); free($4); }
    | identifier ':' KW_FOR identifier KW_AS identifier KW_INSENSITIVE KW_CURSOR KW_FOR query_expr KW_DO stmt_list KW_END KW_FOR identifier
        { $$ = ast_for_stmt($1, $4, $6, true, false, $10, ast_stmt_list($12)); free($1); free($4); free($6); free($15); }
    ;

case_stmt
    : KW_CASE scalar_expr case_stmt_when_list KW_END KW_CASE
        { $$ = ast_case_stmt(true, $2, $3, NULL); }
    | KW_CASE scalar_expr case_stmt_when_list KW_ELSE stmt_list KW_END KW_CASE
        { $$ = ast_case_stmt(true, $2, $3, ast_stmt_list($5)); }
    | KW_CASE case_stmt_when_list KW_END KW_CASE
        { $$ = ast_case_stmt(false, NULL, $2, NULL); }
    | KW_CASE case_stmt_when_list KW_ELSE stmt_list KW_END KW_CASE
        { $$ = ast_case_stmt(false, NULL, $2, ast_stmt_list($4)); }
    ;

case_stmt_when_list
    : case_stmt_when
        { $$ = ast_list_single($1); }
    | case_stmt_when_list case_stmt_when
        { ast_list_append($1, $2); $$ = $1; }
    ;

case_stmt_when
    : KW_WHEN scalar_expr KW_THEN stmt_list
        { $$ = ast_when_clause($2, ast_stmt_list($4)); }
    ;

/* ========== Cursor Statements ========== */

declare_cursor_stmt
    : KW_DECLARE identifier KW_CURSOR KW_FOR query_expr
        { $$ = ast_declare_cursor($2, $5, false, false, false); free($2); }
    | KW_DECLARE identifier KW_SCROLL KW_CURSOR KW_FOR query_expr
        { $$ = ast_declare_cursor($2, $6, true, false, false); free($2); }
    | KW_DECLARE identifier KW_INSENSITIVE KW_CURSOR KW_FOR query_expr
        { $$ = ast_declare_cursor($2, $6, false, true, false); free($2); }
    | KW_DECLARE identifier KW_INSENSITIVE KW_SCROLL KW_CURSOR KW_FOR query_expr
        { $$ = ast_declare_cursor($2, $7, true, true, false); free($2); }
    | KW_DECLARE identifier KW_CURSOR KW_WITH KW_HOLD KW_FOR query_expr
        { $$ = ast_declare_cursor($2, $7, false, false, true); free($2); }
    | KW_DECLARE identifier KW_SCROLL KW_CURSOR KW_WITH KW_HOLD KW_FOR query_expr
        { $$ = ast_declare_cursor($2, $8, true, false, true); free($2); }
    | KW_DECLARE identifier KW_INSENSITIVE KW_CURSOR KW_WITH KW_HOLD KW_FOR query_expr
        { $$ = ast_declare_cursor($2, $8, false, true, true); free($2); }
    /* Cursor with updatability clause */
    | KW_DECLARE identifier KW_CURSOR KW_FOR query_expr KW_FOR KW_UPDATE
        { $$ = ast_declare_cursor($2, $5, false, false, false); free($2); }
    | KW_DECLARE identifier KW_CURSOR KW_FOR query_expr KW_FOR KW_READ KW_ONLY
        { $$ = ast_declare_cursor($2, $5, false, false, false); free($2); }
    | KW_DECLARE identifier KW_CURSOR KW_FOR query_expr KW_FOR KW_UPDATE KW_OF identifier_list
        { $$ = ast_declare_cursor($2, $5, false, false, false); free($2); }
    | KW_DECLARE identifier KW_INSENSITIVE KW_SCROLL KW_CURSOR KW_WITH KW_HOLD KW_FOR query_expr
        { $$ = ast_declare_cursor($2, $9, true, true, true); free($2); }
    ;

open_cursor_stmt
    : KW_OPEN identifier
        { $$ = ast_open_cursor($2); free($2); }
    ;

fetch_stmt
    : KW_FETCH identifier KW_INTO identifier_list
        { $$ = ast_fetch($2, "NEXT", NULL, $4); free($2); }
    | KW_FETCH KW_FROM identifier KW_INTO identifier_list
        { $$ = ast_fetch($3, "NEXT", NULL, $5); free($3); }
    | KW_FETCH KW_NEXT KW_FROM identifier KW_INTO identifier_list
        { $$ = ast_fetch($4, "NEXT", NULL, $6); free($4); }
    | KW_FETCH KW_PRIOR KW_FROM identifier KW_INTO identifier_list
        { $$ = ast_fetch($4, "PRIOR", NULL, $6); free($4); }
    | KW_FETCH KW_FIRST KW_FROM identifier KW_INTO identifier_list
        { $$ = ast_fetch($4, "FIRST", NULL, $6); free($4); }
    | KW_FETCH KW_LAST KW_FROM identifier KW_INTO identifier_list
        { $$ = ast_fetch($4, "LAST", NULL, $6); free($4); }
    | KW_FETCH KW_ABSOLUTE scalar_expr KW_FROM identifier KW_INTO identifier_list
        { $$ = ast_fetch($5, "ABSOLUTE", $3, $7); free($5); }
    | KW_FETCH KW_RELATIVE scalar_expr KW_FROM identifier KW_INTO identifier_list
        { $$ = ast_fetch($5, "RELATIVE", $3, $7); free($5); }
    ;

close_cursor_stmt
    : KW_CLOSE identifier
        { $$ = ast_close_cursor($2); free($2); }
    ;

/* ========== GRANT/REVOKE Statements ========== */

grant_stmt
    : KW_GRANT privilege_list KW_ON object_type table_name KW_TO grantee_list
        { $$ = ast_grant($2, $4, $5, $7, false); }
    | KW_GRANT privilege_list KW_ON object_type table_name KW_TO grantee_list KW_WITH KW_GRANT KW_OPTION
        { $$ = ast_grant($2, $4, $5, $7, true); }
    | KW_GRANT privilege_list KW_ON table_name KW_TO grantee_list
        { $$ = ast_grant($2, ast_ident("TABLE"), $4, $6, false); }
    | KW_GRANT privilege_list KW_ON table_name KW_TO grantee_list KW_WITH KW_GRANT KW_OPTION
        { $$ = ast_grant($2, ast_ident("TABLE"), $4, $6, true); }
    ;

revoke_stmt
    : KW_REVOKE privilege_list KW_ON object_type table_name KW_FROM grantee_list
        { $$ = ast_revoke(false, $2, $4, $5, $7, false); }
    | KW_REVOKE privilege_list KW_ON object_type table_name KW_FROM grantee_list KW_CASCADE
        { $$ = ast_revoke(false, $2, $4, $5, $7, true); }
    | KW_REVOKE privilege_list KW_ON object_type table_name KW_FROM grantee_list KW_RESTRICT
        { $$ = ast_revoke(false, $2, $4, $5, $7, false); }
    | KW_REVOKE privilege_list KW_ON table_name KW_FROM grantee_list
        { $$ = ast_revoke(false, $2, ast_ident("TABLE"), $4, $6, false); }
    | KW_REVOKE privilege_list KW_ON table_name KW_FROM grantee_list KW_CASCADE
        { $$ = ast_revoke(false, $2, ast_ident("TABLE"), $4, $6, true); }
    | KW_REVOKE privilege_list KW_ON table_name KW_FROM grantee_list KW_RESTRICT
        { $$ = ast_revoke(false, $2, ast_ident("TABLE"), $4, $6, false); }
    | KW_REVOKE KW_GRANT KW_OPTION KW_FOR privilege_list KW_ON object_type table_name KW_FROM grantee_list
        { $$ = ast_revoke(true, $5, $7, $8, $10, false); }
    | KW_REVOKE KW_GRANT KW_OPTION KW_FOR privilege_list KW_ON table_name KW_FROM grantee_list
        { $$ = ast_revoke(true, $5, ast_ident("TABLE"), $7, $9, false); }
    ;

privilege_list
    : KW_ALL KW_PRIVILEGES
        { $$ = ast_list_single(ast_privilege("ALL PRIVILEGES", NULL)); }
    | KW_ALL
        { $$ = ast_list_single(ast_privilege("ALL", NULL)); }
    | privilege
        { $$ = ast_list_single($1); }
    | privilege_list ',' privilege
        { ast_list_append($1, $3); $$ = $1; }
    ;

privilege
    : KW_SELECT
        { $$ = ast_privilege("SELECT", NULL); }
    | KW_SELECT '(' identifier_list ')'
        { $$ = ast_privilege("SELECT", $3); }
    | KW_INSERT
        { $$ = ast_privilege("INSERT", NULL); }
    | KW_INSERT '(' identifier_list ')'
        { $$ = ast_privilege("INSERT", $3); }
    | KW_UPDATE
        { $$ = ast_privilege("UPDATE", NULL); }
    | KW_UPDATE '(' identifier_list ')'
        { $$ = ast_privilege("UPDATE", $3); }
    | KW_DELETE
        { $$ = ast_privilege("DELETE", NULL); }
    | KW_REFERENCES
        { $$ = ast_privilege("REFERENCES", NULL); }
    | KW_REFERENCES '(' identifier_list ')'
        { $$ = ast_privilege("REFERENCES", $3); }
    | KW_USAGE
        { $$ = ast_privilege("USAGE", NULL); }
    | KW_TRIGGER
        { $$ = ast_privilege("TRIGGER", NULL); }
    | KW_EXECUTE
        { $$ = ast_privilege("EXECUTE", NULL); }
    ;

object_type
    : KW_TABLE
        { $$ = ast_ident("TABLE"); }
    | KW_DOMAIN
        { $$ = ast_ident("DOMAIN"); }
    | KW_FUNCTION
        { $$ = ast_ident("FUNCTION"); }
    | KW_PROCEDURE
        { $$ = ast_ident("PROCEDURE"); }
    | KW_SCHEMA
        { $$ = ast_ident("SCHEMA"); }
    ;

grantee_list
    : grantee
        { $$ = ast_list_single($1); }
    | grantee_list ',' grantee
        { ast_list_append($1, $3); $$ = $1; }
    ;

grantee
    : identifier
        { $$ = ast_ident($1); free($1); }
    ;

/* ========== Role Statements ========== */

create_role_stmt
    : KW_CREATE KW_ROLE identifier
        { $$ = ast_create_role($3, false); free($3); }
    | KW_CREATE KW_ROLE identifier KW_WITH KW_ADMIN KW_OPTION
        { $$ = ast_create_role($3, true); free($3); }
    ;

drop_role_stmt
    : KW_DROP KW_ROLE identifier
        { $$ = ast_drop_role($3); free($3); }
    ;

/* ========== Triggers ========== */

create_trigger_stmt
    : KW_CREATE KW_TRIGGER identifier trigger_timing trigger_event KW_ON table_name
      trigger_referencing_opt trigger_granularity trigger_when_opt trigger_action
        { $$ = ast_create_trigger($3, $4, $5, $7, NULL, $8, $9, $10, $11); free($3); }
    ;

trigger_timing
    : KW_BEFORE
        { $$ = "BEFORE"; }
    | KW_AFTER
        { $$ = "AFTER"; }
    | KW_INSTEAD KW_OF
        { $$ = "INSTEAD OF"; }
    ;

trigger_event
    : KW_INSERT
        { $$ = "INSERT"; }
    | KW_DELETE
        { $$ = "DELETE"; }
    | KW_UPDATE
        { $$ = "UPDATE"; }
    | KW_UPDATE KW_OF column_list
        { $$ = "UPDATE"; /* column list handled separately */ }
    ;

trigger_referencing_opt
    : /* empty */
        { $$ = NULL; }
    | KW_REFERENCING trigger_ref_list
        { $$ = $2; }
    ;

trigger_ref_list
    : trigger_ref
        { $$ = ast_list_single($1); }
    | trigger_ref_list trigger_ref
        { ast_list_append($1, $2); $$ = $1; }
    ;

trigger_ref
    : KW_OLD KW_ROW KW_AS identifier
        { $$ = ast_ident($4); free($4); }
    | KW_NEW KW_ROW KW_AS identifier
        { $$ = ast_ident($4); free($4); }
    | KW_OLD KW_TABLE KW_AS identifier
        { $$ = ast_ident($4); free($4); }
    | KW_NEW KW_TABLE KW_AS identifier
        { $$ = ast_ident($4); free($4); }
    ;

trigger_granularity
    : /* empty */
        { $$ = false; }
    | KW_FOR KW_EACH KW_ROW
        { $$ = true; }
    | KW_FOR KW_EACH KW_STATEMENT
        { $$ = false; }
    ;

trigger_when_opt
    : /* empty */
        { $$ = NULL; }
    | KW_WHEN '(' scalar_expr ')'
        { $$ = $3; }
    ;

trigger_action
    : stmt
        { $$ = $1; }
    | KW_BEGIN KW_ATOMIC stmt_list KW_END
        { $$ = ast_stmt_list($3); }
    ;

drop_trigger_stmt
    : KW_DROP KW_TRIGGER identifier
        { $$ = ast_drop_trigger($3); free($3); }
    ;

/* ========== Procedures and Functions ========== */

create_procedure_stmt
    : KW_CREATE KW_PROCEDURE qualified_name '(' param_list_opt ')' routine_characteristics routine_body
        { $$ = ast_create_procedure($3->data.ident.name, $5, $7, $8); }
    ;

create_function_stmt
    : KW_CREATE KW_FUNCTION qualified_name '(' param_list_opt ')' KW_RETURNS data_type routine_characteristics routine_body
        { $$ = ast_create_function($3->data.ident.name, $5, $8, $9, $10); }
    ;

param_list_opt
    : /* empty */
        { $$ = NULL; }
    | param_list
        { $$ = $1; }
    ;

param_list
    : param_decl
        { $$ = ast_list_single($1); }
    | param_list ',' param_decl
        { ast_list_append($1, $3); $$ = $1; }
    ;

param_decl
    : param_mode identifier data_type
        { $$ = ast_param_decl($1, $2, $3); free($2); }
    | identifier data_type
        { $$ = ast_param_decl("IN", $1, $2); free($1); }
    ;

param_mode
    : KW_IN
        { $$ = "IN"; }
    | KW_OUT
        { $$ = "OUT"; }
    | KW_INOUT
        { $$ = "INOUT"; }
    ;

routine_characteristics
    : /* empty */
        { $$ = NULL; }
    | routine_characteristics KW_LANGUAGE KW_SQL
        { $$ = $1; }
    | routine_characteristics KW_SPECIFIC identifier
        { $$ = $1; free($3); }
    | routine_characteristics KW_DETERMINISTIC
        { $$ = $1; }
    | routine_characteristics KW_NOT KW_DETERMINISTIC
        { $$ = $1; }
    | routine_characteristics KW_CONTAINS KW_SQL
        { $$ = $1; }
    | routine_characteristics KW_NO KW_SQL
        { $$ = $1; }
    | routine_characteristics KW_READS KW_SQL KW_DATA
        { $$ = $1; }
    | routine_characteristics KW_MODIFIES KW_SQL KW_DATA
        { $$ = $1; }
    | routine_characteristics KW_SQL KW_SECURITY KW_DEFINER
        { $$ = $1; }
    | routine_characteristics KW_SQL KW_SECURITY KW_INVOKER
        { $$ = $1; }
    ;

routine_body
    : stmt
        { $$ = $1; }
    | KW_BEGIN stmt_list KW_END
        { $$ = ast_stmt_list($2); }
    | KW_BEGIN KW_ATOMIC stmt_list KW_END
        { $$ = ast_stmt_list($3); }
    ;

call_stmt
    : KW_CALL qualified_name '(' ')'
        { $$ = ast_call_stmt($2, NULL); }
    | KW_CALL qualified_name '(' expr_list ')'
        { $$ = ast_call_stmt($2, $4); }
    ;

return_stmt
    : KW_RETURN scalar_expr
        { $$ = ast_return_stmt($2); }
    | KW_RETURN
        { $$ = ast_return_stmt(NULL); }
    ;

drop_procedure_stmt
    : KW_DROP KW_PROCEDURE qualified_name
        { $$ = ast_drop_procedure($3->data.ident.name, false); }
    | KW_DROP KW_PROCEDURE qualified_name KW_CASCADE
        { $$ = ast_drop_procedure($3->data.ident.name, true); }
    | KW_DROP KW_PROCEDURE qualified_name KW_RESTRICT
        { $$ = ast_drop_procedure($3->data.ident.name, false); }
    ;

drop_function_stmt
    : KW_DROP KW_FUNCTION qualified_name
        { $$ = ast_drop_function($3->data.ident.name, false); }
    | KW_DROP KW_FUNCTION qualified_name KW_CASCADE
        { $$ = ast_drop_function($3->data.ident.name, true); }
    | KW_DROP KW_FUNCTION qualified_name KW_RESTRICT
        { $$ = ast_drop_function($3->data.ident.name, false); }
    ;

/* ========== Control Flow Statements ========== */

if_stmt
    : KW_IF scalar_expr KW_THEN stmt_list elseif_list_opt KW_ELSE stmt_list KW_END KW_IF
        { $$ = ast_if_stmt($2, ast_stmt_list($4), $5, ast_stmt_list($7)); }
    | KW_IF scalar_expr KW_THEN stmt_list elseif_list_opt KW_END KW_IF
        { $$ = ast_if_stmt($2, ast_stmt_list($4), $5, NULL); }
    ;

elseif_list_opt
    : /* empty */
        { $$ = NULL; }
    | elseif_list_opt elseif_clause
        { if ($1 == NULL) $$ = ast_list_single($2); else { ast_list_append($1, $2); $$ = $1; } }
    ;

elseif_clause
    : KW_ELSEIF scalar_expr KW_THEN stmt_list
        { $$ = ast_elseif_clause($2, ast_stmt_list($4)); }
    ;

while_stmt
    : KW_WHILE scalar_expr KW_DO stmt_list KW_END KW_WHILE
        { $$ = ast_while_stmt(NULL, $2, ast_stmt_list($4)); }
    | identifier ':' KW_WHILE scalar_expr KW_DO stmt_list KW_END KW_WHILE identifier
        { $$ = ast_while_stmt($1, $4, ast_stmt_list($6)); free($1); free($9); }
    ;

loop_stmt
    : KW_LOOP stmt_list KW_END KW_LOOP
        { $$ = ast_loop_stmt(NULL, ast_stmt_list($2)); }
    | identifier ':' KW_LOOP stmt_list KW_END KW_LOOP identifier
        { $$ = ast_loop_stmt($1, ast_stmt_list($4)); free($1); free($7); }
    ;

repeat_stmt
    : KW_REPEAT stmt_list KW_UNTIL scalar_expr KW_END KW_REPEAT
        { $$ = ast_repeat_stmt(NULL, ast_stmt_list($2), $4); }
    | identifier ':' KW_REPEAT stmt_list KW_UNTIL scalar_expr KW_END KW_REPEAT identifier
        { $$ = ast_repeat_stmt($1, ast_stmt_list($4), $6); free($1); free($9); }
    ;

leave_stmt
    : KW_LEAVE identifier
        { $$ = ast_leave_stmt($2); free($2); }
    ;

iterate_stmt
    : KW_ITERATE identifier
        { $$ = ast_iterate_stmt($2); free($2); }
    ;

declare_handler_stmt
    : KW_DECLARE handler_type KW_HANDLER KW_FOR condition_list stmt
        { $$ = ast_declare_handler($2, $5, $6); }
    ;

handler_type
    : KW_CONTINUE
        { $$ = "CONTINUE"; }
    | KW_EXIT
        { $$ = "EXIT"; }
    | KW_UNDO
        { $$ = "UNDO"; }
    ;

condition_list
    : condition_value
        { $$ = ast_list_single($1); }
    | condition_list ',' condition_value
        { ast_list_append($1, $3); $$ = $1; }
    ;

condition_value
    : KW_SQLSTATE STRING_LITERAL
        { $$ = ast_string_lit($2); free($2); }
    | KW_SQLEXCEPTION
        { $$ = ast_ident("SQLEXCEPTION"); }
    | KW_SQLWARNING
        { $$ = ast_ident("SQLWARNING"); }
    | KW_NOT KW_FOUND
        { $$ = ast_ident("NOT FOUND"); }
    | identifier
        { $$ = ast_ident($1); free($1); }
    ;

signal_stmt
    : KW_SIGNAL KW_SQLSTATE STRING_LITERAL
        { $$ = ast_signal_stmt(NULL, $3); free($3); }
    | KW_SIGNAL identifier
        { $$ = ast_signal_stmt($2, NULL); free($2); }
    ;

resignal_stmt
    : KW_RESIGNAL
        { $$ = ast_resignal_stmt(NULL, NULL); }
    | KW_RESIGNAL KW_SQLSTATE STRING_LITERAL
        { $$ = ast_resignal_stmt(NULL, $3); free($3); }
    | KW_RESIGNAL identifier
        { $$ = ast_resignal_stmt($2, NULL); free($2); }
    ;

/* ========== Dynamic SQL Statements ========== */

/* PREPARE: PREPARE stmt_name FROM sql_string */
prepare_stmt
    : KW_PREPARE identifier KW_FROM scalar_expr
        { $$ = ast_prepare($2, $4); free($2); }
    ;

/* EXECUTE: EXECUTE stmt_name [INTO targets] [USING sources] */
execute_stmt
    : KW_EXECUTE identifier
        { $$ = ast_execute($2, NULL, NULL); free($2); }
    | KW_EXECUTE identifier KW_INTO identifier_list
        { $$ = ast_execute($2, $4, NULL); free($2); }
    | KW_EXECUTE identifier KW_USING identifier_list
        { $$ = ast_execute($2, NULL, $4); free($2); }
    | KW_EXECUTE identifier KW_INTO identifier_list KW_USING identifier_list
        { $$ = ast_execute($2, $4, $6); free($2); }
    | KW_EXECUTE KW_IMMEDIATE scalar_expr
        { $$ = ast_execute_immediate($3, NULL, NULL); }
    | KW_EXECUTE KW_IMMEDIATE scalar_expr KW_INTO identifier_list
        { $$ = ast_execute_immediate($3, $5, NULL); }
    | KW_EXECUTE KW_IMMEDIATE scalar_expr KW_USING identifier_list
        { $$ = ast_execute_immediate($3, NULL, $5); }
    | KW_EXECUTE KW_IMMEDIATE scalar_expr KW_INTO identifier_list KW_USING identifier_list
        { $$ = ast_execute_immediate($3, $5, $7); }
    ;

/* DEALLOCATE PREPARE: DEALLOCATE PREPARE stmt_name */
deallocate_prepare_stmt
    : KW_DEALLOCATE KW_PREPARE identifier
        { $$ = ast_deallocate_prepare($3); free($3); }
    ;

/* ALLOCATE CURSOR: allocate a dynamic cursor for a prepared statement */
allocate_cursor_stmt
    : KW_ALLOCATE identifier KW_CURSOR KW_FOR identifier
        { $$ = ast_allocate_cursor($2, $5, false, false); free($2); free($5); }
    | KW_ALLOCATE identifier KW_SCROLL KW_CURSOR KW_FOR identifier
        { $$ = ast_allocate_cursor($2, $6, true, false); free($2); free($6); }
    | KW_ALLOCATE identifier KW_INSENSITIVE KW_CURSOR KW_FOR identifier
        { $$ = ast_allocate_cursor($2, $6, false, true); free($2); free($6); }
    | KW_ALLOCATE identifier KW_INSENSITIVE KW_SCROLL KW_CURSOR KW_FOR identifier
        { $$ = ast_allocate_cursor($2, $7, true, true); free($2); free($7); }
    ;

/* DESCRIBE: DESCRIBE [INPUT|OUTPUT] stmt_name USING [SQL] DESCRIPTOR descriptor */
describe_stmt
    : KW_DESCRIBE identifier KW_USING KW_DESCRIPTOR identifier
        { $$ = ast_describe($2, $5, false); free($2); free($5); }
    | KW_DESCRIBE identifier KW_USING KW_SQL KW_DESCRIPTOR identifier
        { $$ = ast_describe($2, $6, false); free($2); free($6); }
    | KW_DESCRIBE KW_OUTPUT identifier KW_USING KW_DESCRIPTOR identifier
        { $$ = ast_describe($3, $6, false); free($3); free($6); }
    | KW_DESCRIBE KW_OUTPUT identifier KW_USING KW_SQL KW_DESCRIPTOR identifier
        { $$ = ast_describe($3, $7, false); free($3); free($7); }
    | KW_DESCRIBE KW_INPUT identifier KW_USING KW_DESCRIPTOR identifier
        { $$ = ast_describe($3, $6, true); free($3); free($6); }
    | KW_DESCRIBE KW_INPUT identifier KW_USING KW_SQL KW_DESCRIPTOR identifier
        { $$ = ast_describe($3, $7, true); free($3); free($7); }
    ;

/* ALLOCATE DESCRIPTOR: ALLOCATE [SQL] DESCRIPTOR name [WITH MAX count] */
allocate_descriptor_stmt
    : KW_ALLOCATE KW_DESCRIPTOR identifier
        { $$ = ast_allocate_descriptor($3, NULL); free($3); }
    | KW_ALLOCATE KW_SQL KW_DESCRIPTOR identifier
        { $$ = ast_allocate_descriptor($4, NULL); free($4); }
    | KW_ALLOCATE KW_DESCRIPTOR identifier KW_WITH KW_MAX scalar_expr
        { $$ = ast_allocate_descriptor($3, $6); free($3); }
    | KW_ALLOCATE KW_SQL KW_DESCRIPTOR identifier KW_WITH KW_MAX scalar_expr
        { $$ = ast_allocate_descriptor($4, $7); free($4); }
    ;

/* DEALLOCATE DESCRIPTOR: DEALLOCATE [SQL] DESCRIPTOR name */
deallocate_descriptor_stmt
    : KW_DEALLOCATE KW_DESCRIPTOR identifier
        { $$ = ast_deallocate_descriptor($3); free($3); }
    | KW_DEALLOCATE KW_SQL KW_DESCRIPTOR identifier
        { $$ = ast_deallocate_descriptor($4); free($4); }
    ;

/* SET DESCRIPTOR: SET [SQL] DESCRIPTOR name COUNT = value
                   SET [SQL] DESCRIPTOR name VALUE item_number assignments */
set_descriptor_stmt
    : KW_SET KW_DESCRIPTOR identifier KW_COUNT '=' scalar_expr
        { $$ = ast_set_descriptor($3, NULL, ast_list_single(ast_set_clause(ast_ident("COUNT"), $6))); free($3); }
    | KW_SET KW_SQL KW_DESCRIPTOR identifier KW_COUNT '=' scalar_expr
        { $$ = ast_set_descriptor($4, NULL, ast_list_single(ast_set_clause(ast_ident("COUNT"), $7))); free($4); }
    | KW_SET KW_DESCRIPTOR identifier KW_VALUE scalar_expr descriptor_item_list
        { $$ = ast_set_descriptor($3, $5, $6); free($3); }
    | KW_SET KW_SQL KW_DESCRIPTOR identifier KW_VALUE scalar_expr descriptor_item_list
        { $$ = ast_set_descriptor($4, $6, $7); free($4); }
    ;

/* GET DESCRIPTOR: GET [SQL] DESCRIPTOR name target = COUNT
                   GET [SQL] DESCRIPTOR name VALUE item_number assignments */
get_descriptor_stmt
    : KW_GET KW_DESCRIPTOR identifier identifier '=' KW_COUNT
        { $$ = ast_get_descriptor($3, NULL, ast_list_single(ast_set_clause(ast_ident($4), ast_ident("COUNT")))); free($3); free($4); }
    | KW_GET KW_SQL KW_DESCRIPTOR identifier identifier '=' KW_COUNT
        { $$ = ast_get_descriptor($4, NULL, ast_list_single(ast_set_clause(ast_ident($5), ast_ident("COUNT")))); free($4); free($5); }
    | KW_GET KW_DESCRIPTOR identifier KW_VALUE scalar_expr descriptor_item_list
        { $$ = ast_get_descriptor($3, $5, $6); free($3); }
    | KW_GET KW_SQL KW_DESCRIPTOR identifier KW_VALUE scalar_expr descriptor_item_list
        { $$ = ast_get_descriptor($4, $6, $7); free($4); }
    ;

descriptor_item_list
    : descriptor_item
        { $$ = ast_list_single($1); }
    | descriptor_item_list ',' descriptor_item
        { ast_list_append($1, $3); $$ = $1; }
    ;

descriptor_item
    : identifier '=' identifier
        { $$ = ast_set_clause(ast_ident($1), ast_ident($3)); free($1); free($3); }
    ;

%%

void yyerror(const char *s) {
    fprintf(stderr, "Error at line %d: %s\n", lex_lineno, s);
}
