/*
 * ast.h - SQL:1999 Abstract Syntax Tree Definitions
 *
 * Simple tagged union AST for educational purposes.
 * Line numbers are captured automatically via extern lex_lineno.
 */

#ifndef SQL99_AST_H
#define SQL99_AST_H

#include <stdlib.h>
#include <stdbool.h>

/* Line and column numbers from lexer */
extern int lex_lineno;
extern int lex_col;
extern const char *lex_filename;

/* Forward declarations */
typedef struct AstNode AstNode;
typedef struct AstList AstList;

/* ========== Operator Types ========== */

typedef enum {
    /* Binary arithmetic operators */
    OP_ADD, OP_SUB, OP_MUL, OP_DIV, OP_MOD,
    /* String concatenation */
    OP_CONCAT,
    /* Comparison operators */
    OP_EQ, OP_NE, OP_LT, OP_LE, OP_GT, OP_GE,
    /* Logical operators */
    OP_AND, OP_OR, OP_NOT,
    /* Unary operators */
    OP_UNARY_PLUS, OP_UNARY_MINUS
} Operator;

/* ========== Join Types ========== */

typedef enum {
    JOIN_INNER, JOIN_LEFT, JOIN_RIGHT, JOIN_FULL,
    JOIN_CROSS, JOIN_NATURAL, JOIN_UNION
} JoinType;

/* ========== Set Operation Types ========== */

typedef enum {
    SETOP_UNION, SETOP_INTERSECT, SETOP_EXCEPT
} SetOpType;

/* ========== Data Type Kinds ========== */

typedef enum {
    /* Character types */
    DT_CHAR, DT_VARCHAR, DT_CLOB,
    DT_NCHAR, DT_NVARCHAR, DT_NCLOB,
    /* Numeric types */
    DT_SMALLINT, DT_INTEGER, DT_BIGINT,
    DT_NUMERIC, DT_DECIMAL, DT_FLOAT, DT_REAL, DT_DOUBLE,
    /* Boolean */
    DT_BOOLEAN,
    /* Datetime types */
    DT_DATE, DT_TIME, DT_TIMESTAMP, DT_INTERVAL,
    /* Binary types */
    DT_BIT, DT_BIT_VARYING, DT_BLOB,
    /* Collection types */
    DT_ARRAY, DT_ROW,
    /* Reference type */
    DT_REF
} DataTypeKind;

/* ========== Aggregate Function Types ========== */

typedef enum {
    AGG_COUNT, AGG_COUNT_STAR, AGG_SUM, AGG_AVG,
    AGG_MIN, AGG_MAX, AGG_EVERY, AGG_ANY, AGG_SOME
} AggregateType;

/* ========== Interval Field Types ========== */

typedef enum {
    INTV_YEAR, INTV_MONTH, INTV_DAY,
    INTV_HOUR, INTV_MINUTE, INTV_SECOND,
    INTV_TIMEZONE_HOUR, INTV_TIMEZONE_MINUTE
} IntervalField;

/* ========== Referential Actions ========== */

typedef enum {
    REF_CASCADE, REF_RESTRICT, REF_SET_NULL,
    REF_SET_DEFAULT, REF_NO_ACTION
} RefAction;

/* ========== Match Types ========== */

typedef enum {
    MATCH_SIMPLE, MATCH_PARTIAL, MATCH_FULL
} MatchType;

/* ========== Constraint Deferrability ========== */

typedef enum {
    DEFER_NOT_SPECIFIED,    /* No deferrability clause */
    DEFER_NOT_DEFERRABLE,   /* NOT DEFERRABLE */
    DEFER_DEFERRABLE_IMMEDIATE,  /* DEFERRABLE INITIALLY IMMEDIATE */
    DEFER_DEFERRABLE_DEFERRED    /* DEFERRABLE INITIALLY DEFERRED */
} Deferrability;

/* ========== Trim Specification ========== */

typedef enum {
    TRIM_LEADING, TRIM_TRAILING, TRIM_BOTH
} TrimSpec;

/* ========== Quantifier Types ========== */

typedef enum {
    QUANT_ANY, QUANT_SOME, QUANT_ALL
} QuantifierType;

/* ========== Grouping Types ========== */

typedef enum {
    GRP_COLUMN, GRP_COLUMNS, GRP_ROLLUP, GRP_CUBE, GRP_GROUPING_SETS, GRP_EMPTY
} GroupingType;

/* ========== Transaction Isolation Levels ========== */

typedef enum {
    ISO_READ_UNCOMMITTED,
    ISO_READ_COMMITTED,
    ISO_REPEATABLE_READ,
    ISO_SERIALIZABLE
} IsolationLevel;

/* ========== Transaction Access Mode ========== */

typedef enum {
    TX_READ_WRITE,
    TX_READ_ONLY
} TxAccessMode;

/* ========== AST Node Kind ========== */

typedef enum {
    /* Literals */
    AST_INT_LIT, AST_DECIMAL_LIT, AST_STRING_LIT, AST_BOOL_LIT,
    AST_NULL_LIT, AST_DATE_LIT, AST_TIME_LIT, AST_TIMESTAMP_LIT,
    AST_INTERVAL_LIT, AST_BIT_LIT, AST_HEX_LIT, AST_PARAM_MARKER,

    /* Names and references */
    AST_IDENT, AST_QUALIFIED_NAME, AST_COLUMN_REF,
    AST_STAR, AST_QUALIFIED_STAR,

    /* Expressions */
    AST_BINOP, AST_UNARYOP, AST_BETWEEN, AST_NOT_BETWEEN,
    AST_IN_LIST, AST_IN_SUBQUERY, AST_NOT_IN_LIST, AST_NOT_IN_SUBQUERY,
    AST_LIKE, AST_NOT_LIKE, AST_SIMILAR_TO, AST_NOT_SIMILAR_TO,
    AST_IS_NULL, AST_IS_NOT_NULL,
    AST_IS_TRUE, AST_IS_FALSE, AST_IS_UNKNOWN,
    AST_IS_NOT_TRUE, AST_IS_NOT_FALSE, AST_IS_NOT_UNKNOWN,
    AST_EXISTS, AST_UNIQUE_PRED, AST_OVERLAPS,
    AST_QUANTIFIED_COMP,
    AST_IS_DISTINCT_FROM, AST_IS_NOT_DISTINCT_FROM,
    AST_IS_OF, AST_IS_NOT_OF,
    AST_TREAT,
    AST_SPECIFICTYPE,
    AST_MATCH_PRED,

    /* CASE expressions */
    AST_CASE_SIMPLE, AST_CASE_SEARCHED, AST_WHEN_CLAUSE,

    /* Functions */
    AST_FUNC_CALL, AST_AGGREGATE, AST_CAST,
    AST_COALESCE, AST_NULLIF,
    AST_EXTRACT, AST_SUBSTRING, AST_TRIM, AST_POSITION,
    AST_UPPER, AST_LOWER, AST_CHAR_LENGTH, AST_OCTET_LENGTH,
    AST_BIT_LENGTH, AST_CARDINALITY, AST_MOD_FUNC, AST_OVERLAY,
    AST_CONVERT, AST_TRANSLATE, AST_COLLATE,
    AST_AT_TIME_ZONE, AST_AT_LOCAL,

    /* Subquery */
    AST_SUBQUERY, AST_SCALAR_SUBQUERY,

    /* Query components */
    AST_QUERY, AST_SELECT, AST_SELECT_ITEM,
    AST_FROM, AST_TABLE_REF, AST_DERIVED_TABLE, AST_LATERAL,
    AST_JOIN, AST_JOIN_USING, AST_JOIN_ON,
    AST_WHERE, AST_GROUP_BY, AST_GROUPING_ELEM, AST_HAVING,
    AST_ORDER_BY, AST_SORT_SPEC,
    AST_WITH, AST_CTE,
    AST_SEARCH_CLAUSE, AST_CYCLE_CLAUSE,

    /* Set operations */
    AST_SET_OP,

    /* Table value constructor */
    AST_VALUES, AST_ROW,

    /* DML */
    AST_INSERT, AST_UPDATE, AST_DELETE,
    AST_SET_CLAUSE, AST_DEFAULT_VALUES,

    /* DDL - Tables */
    AST_CREATE_TABLE, AST_DROP_TABLE, AST_ALTER_TABLE,
    AST_COLUMN_DEF, AST_DATA_TYPE, AST_INTERVAL_QUAL,

    /* Constraints */
    AST_NOT_NULL_CONSTRAINT, AST_DEFAULT_CLAUSE,
    AST_PRIMARY_KEY, AST_UNIQUE_CONSTRAINT, AST_FOREIGN_KEY,
    AST_REFERENCES, AST_CHECK_CONSTRAINT,
    AST_TABLE_CONSTRAINT, AST_CONSTRAINT_NAME,

    /* DDL - Views */
    AST_CREATE_VIEW, AST_DROP_VIEW,

    /* DDL - Index */
    AST_CREATE_INDEX, AST_DROP_INDEX,

    /* DDL - Schema */
    AST_CREATE_SCHEMA, AST_DROP_SCHEMA,

    /* DDL - Domain */
    AST_CREATE_DOMAIN, AST_ALTER_DOMAIN, AST_DROP_DOMAIN,

    /* DDL - Character Set, Collation, Translation */
    AST_CREATE_CHARSET, AST_DROP_CHARSET,
    AST_CREATE_COLLATION, AST_DROP_COLLATION,
    AST_CREATE_TRANSLATION, AST_DROP_TRANSLATION,

    /* DDL - User-defined types */
    AST_CREATE_TYPE, AST_ATTRIBUTE_DEF, AST_ALTER_TYPE, AST_DROP_TYPE,
    AST_CREATE_CAST,
    AST_DROP_CAST,

    /* DDL - User-defined ordering */
    AST_CREATE_ORDERING, AST_DROP_ORDERING,

    /* Type expressions */
    AST_ROW_TYPE_DEF, AST_REF_TYPE,

    /* DEREF function */
    AST_DEREF,

    /* Object-Relational: method invocation */
    AST_METHOD_INVOCATION,  /* expr.method_name([args]) */
    AST_STATIC_METHOD,      /* Type::method_name([args]) */
    AST_NEW,                /* NEW constructor([args]) */
    AST_DEREFERENCE_OP,     /* expr -> attr */

    /* Array/Collection expressions */
    AST_ARRAY_SUBSCRIPT, AST_ARRAY_CONSTRUCTOR, AST_UNNEST,

    /* Dynamic SQL */
    AST_PREPARE, AST_EXECUTE, AST_EXECUTE_IMMEDIATE, AST_DEALLOCATE_PREPARE,
    AST_DESCRIBE, AST_ALLOCATE_DESCRIPTOR, AST_DEALLOCATE_DESCRIPTOR,
    AST_SET_DESCRIPTOR, AST_GET_DESCRIPTOR,

    /* Module/Transform */
    AST_CREATE_MODULE, AST_DROP_MODULE,
    AST_CREATE_TRANSFORM, AST_DROP_TRANSFORM,
    AST_TRANSFORM_GROUP, AST_TRANSFORM_ELEMENT,

    /* Locator statements */
    AST_FREE_LOCATOR, AST_HOLD_LOCATOR,

    /* DDL - Assertions */
    AST_CREATE_ASSERTION, AST_DROP_ASSERTION,

    /* ALTER TABLE actions */
    AST_ALTER_ACTION,

    /* Cursor statements */
    AST_DECLARE_CURSOR, AST_ALLOCATE_CURSOR, AST_OPEN_CURSOR, AST_FETCH, AST_CLOSE_CURSOR,

    /* GRANT/REVOKE */
    AST_GRANT, AST_REVOKE, AST_PRIVILEGE, AST_CREATE_ROLE, AST_DROP_ROLE,

    /* Triggers */
    AST_CREATE_TRIGGER, AST_DROP_TRIGGER,

    /* Procedures and Functions */
    AST_CREATE_PROCEDURE, AST_CREATE_FUNCTION, AST_DROP_PROCEDURE, AST_DROP_FUNCTION,
    AST_ALTER_ROUTINE,
    AST_PARAM_DECL, AST_CALL, AST_RETURN_STMT,

    /* Control Flow */
    AST_IF_STMT, AST_ELSEIF_CLAUSE, AST_LOOP_STMT, AST_WHILE_STMT, AST_REPEAT_STMT,
    AST_LEAVE_STMT, AST_ITERATE_STMT,
    AST_DECLARE_HANDLER, AST_SIGNAL_STMT, AST_RESIGNAL_STMT,

    /* Window functions */
    AST_WINDOW_FUNC, AST_WINDOW_SPEC, AST_PARTITION_BY, AST_FRAME_CLAUSE,
    AST_FRAME_BOUND, AST_WINDOW_DEF,

    /* Transaction statements */
    AST_COMMIT, AST_ROLLBACK, AST_SAVEPOINT,
    AST_RELEASE_SAVEPOINT, AST_START_TRANSACTION, AST_SET_TRANSACTION,

    /* Connection statements */
    AST_CONNECT, AST_DISCONNECT, AST_SET_CONNECTION,

    /* Session statements */
    AST_SET_SCHEMA, AST_SET_CATALOG, AST_SET_ROLE,
    AST_SET_TIME_ZONE, AST_SET_NAMES, AST_SET_PATH,
    AST_SET_SESSION_AUTHORIZATION, AST_SET_CONSTRAINTS,

    /* PSM additions */
    AST_FOR_STMT, AST_CASE_STMT, AST_DECLARE_VAR, AST_SET_VAR,

    /* Diagnostics */
    AST_GET_DIAGNOSTICS, AST_DIAGNOSTICS_ITEM,

    /* Top-level */
    AST_SCRIPT, AST_STMT_LIST, AST_EMPTY_STMT
} AstKind;

/* ========== AST List ========== */

struct AstList {
    AstNode **items;
    int count;
    int capacity;
    struct AstList *next_alloc;
};

/* ========== AST Node ========== */

struct AstNode {
    AstKind kind;
    int lineno;
    union {
        /* Literals */
        long long int_val;
        double decimal_val;
        char *str_val;
        bool bool_val;

        /* Identifier */
        struct { char *name; } ident;

        /* Qualified name (schema.table.column) */
        struct { AstList *parts; } qualified_name;

        /* Binary operation */
        struct { Operator op; AstNode *left; AstNode *right; } binop;

        /* Unary operation */
        struct { Operator op; AstNode *operand; } unaryop;

        /* BETWEEN expr AND expr (with optional SYMMETRIC/ASYMMETRIC modifier) */
        struct { AstNode *expr; AstNode *low; AstNode *high; bool symmetric; } between;

        /* IN (list) */
        struct { AstNode *expr; AstList *values; } in_list;

        /* IN (subquery) */
        struct { AstNode *expr; AstNode *subquery; } in_subquery;

        /* LIKE / SIMILAR TO */
        struct { AstNode *expr; AstNode *pattern; AstNode *escape; } like;

        /* IS NULL / IS TRUE / etc */
        struct { AstNode *expr; } is_pred;

        /* EXISTS / UNIQUE */
        struct { AstNode *subquery; } exists_pred;

        /* OVERLAPS */
        struct { AstNode *left; AstNode *right; } overlaps;

        /* Quantified comparison (= ANY, > ALL, etc) */
        struct { Operator op; QuantifierType quant; AstNode *left; AstNode *subquery; } quant_comp;

        /* IS [NOT] OF (type_list) - type predicate */
        struct { AstNode *expr; AstList *type_list; } is_of;

        /* TREAT(expr AS type) - subtype treatment */
        struct { AstNode *expr; AstNode *target_type; } treat;

        /* expr.SPECIFICTYPE - returns most specific type of UDT value */
        struct { AstNode *expr; } specifictype;

        /* CASE simple: CASE expr WHEN ... */
        struct { AstNode *operand; AstList *when_clauses; AstNode *else_result; } case_simple;

        /* CASE searched: CASE WHEN cond ... */
        struct { AstList *when_clauses; AstNode *else_result; } case_searched;

        /* WHEN clause */
        struct { AstNode *when_expr; AstNode *then_result; } when_clause;

        /* Function call */
        struct { char *name; AstList *args; } func_call;

        /* Aggregate function */
        struct { AggregateType agg_type; bool is_distinct; AstNode *expr; } aggregate;

        /* CAST */
        struct { AstNode *expr; AstNode *data_type; } cast;

        /* COALESCE / NULLIF */
        struct { AstList *args; } coalesce;
        struct { AstNode *expr1; AstNode *expr2; } nullif;

        /* EXTRACT */
        struct { IntervalField field; AstNode *source; } extract;

        /* SUBSTRING */
        struct { AstNode *str; AstNode *start; AstNode *length; } substring;

        /* TRIM */
        struct { TrimSpec spec; AstNode *trim_char; AstNode *source; } trim;

        /* POSITION */
        struct { AstNode *search; AstNode *source; } position;

        /* OVERLAY: OVERLAY(str PLACING replacement FROM start [FOR length]) */
        struct { AstNode *str; AstNode *placement; AstNode *start; AstNode *length; } overlay;

        /* MOD function: MOD(dividend, divisor) */
        struct { AstNode *dividend; AstNode *divisor; } mod_func;

        /* CONVERT: CONVERT(expr USING conversion_name) */
        struct { AstNode *expr; char *conversion_name; } convert_func;

        /* TRANSLATE: TRANSLATE(expr USING translation_name) */
        struct { AstNode *expr; char *translation_name; } translate_func;

        /* COLLATE: expr COLLATE collation_name */
        struct { AstNode *expr; char *collation_name; } collate_expr;

        /* AT TIME ZONE: expr AT TIME ZONE time_zone */
        struct { AstNode *expr; AstNode *time_zone; } at_time_zone;

        /* AT LOCAL: expr AT LOCAL */
        struct { AstNode *expr; } at_local;

        /* Subquery */
        struct { AstNode *query; } subquery;

        /* Query expression */
        struct { AstNode *with_clause; AstNode *body; AstNode *order_by; } query;

        /* SELECT clause (into_targets for SELECT INTO) */
        struct { bool is_distinct; bool is_all; AstList *items; AstList *into_targets; AstNode *from; AstNode *where; AstNode *group_by; AstNode *having; AstList *window_defs; } select_stmt;

        /* Select item: expr [AS alias] */
        struct { AstNode *expr; char *alias; } select_item;

        /* FROM clause */
        struct { AstList *tables; } from_clause;

        /* Table reference: name [AS alias] with optional ONLY modifier */
        struct { AstNode *table; char *alias; AstList *column_aliases; bool is_only; } table_ref;

        /* Derived table: (subquery) AS alias */
        struct { AstNode *subquery; char *alias; AstList *column_aliases; } derived_table;

        /* LATERAL */
        struct { AstNode *subquery; } lateral;

        /* JOIN */
        struct { JoinType join_type; AstNode *left; AstNode *right; AstNode *condition; } join;

        /* JOIN USING */
        struct { AstList *columns; } join_using;

        /* WHERE clause */
        struct { AstNode *condition; } where_clause;

        /* GROUP BY clause */
        struct { AstList *items; } group_by;

        /* Grouping element */
        struct { GroupingType type; AstList *columns; } grouping_elem;

        /* HAVING clause */
        struct { AstNode *condition; } having_clause;

        /* ORDER BY clause */
        struct { AstList *specs; } order_by;

        /* Sort specification */
        struct { AstNode *expr; bool is_desc; bool nulls_first; bool nulls_last; } sort_spec;

        /* WITH clause */
        struct { bool is_recursive; AstList *ctes; } with_clause;

        /* Common table expression */
        struct { char *name; AstList *column_names; AstNode *query; AstNode *search_clause; AstNode *cycle_clause; } cte;

        /* SEARCH clause for recursive CTEs */
        struct { char *order; AstList *sort_list; char *seq_col; } search_clause;

        /* CYCLE clause for recursive CTEs */
        struct { AstList *columns; char *mark_col; AstNode *mark_val; AstNode *default_val; char *path_col; } cycle_clause;

        /* Set operation (UNION, INTERSECT, EXCEPT) */
        struct { SetOpType op_type; bool is_all; bool is_corresponding; AstList *corresponding_columns; AstNode *left; AstNode *right; } set_op;

        /* VALUES clause */
        struct { AstList *rows; } values;

        /* Row constructor */
        struct { AstList *exprs; } row;

        /* INSERT statement */
        struct { AstNode *table; AstList *columns; AstNode *source; } insert_stmt;

        /* UPDATE statement (cursor_name for positioned UPDATE: WHERE CURRENT OF) */
        struct { AstNode *table; char *alias; AstList *set_clauses; AstNode *where; char *cursor_name; bool is_only; } update_stmt;

        /* SET clause */
        struct { AstNode *column; AstNode *value; } set_clause;

        /* DELETE statement (cursor_name for positioned DELETE: WHERE CURRENT OF) */
        struct { AstNode *table; char *alias; AstNode *where; char *cursor_name; bool is_only; } delete_stmt;

        /* CREATE TABLE */
        struct { AstNode *name; AstList *elements; bool is_temp; bool is_global; } create_table;

        /* Column definition */
        struct { char *name; AstNode *data_type; AstList *constraints; } column_def;

        /* Data type */
        struct { DataTypeKind type_kind; int precision; int scale; bool with_tz; AstNode *interval_qual; AstNode *element_type; int array_size; } data_type;

        /* Interval qualifier */
        struct { IntervalField start_field; IntervalField end_field; int precision; int frac_precision; } interval_qual;

        /* Default clause */
        struct { AstNode *value; } default_clause;

        /* Primary key / Unique constraint */
        struct { AstList *columns; char *constraint_name; Deferrability deferrability; } pk_constraint;

        /* Foreign key / References */
        struct { AstList *columns; AstNode *ref_table; AstList *ref_columns; MatchType match_type; RefAction on_delete; RefAction on_update; char *constraint_name; Deferrability deferrability; } fk_constraint;

        /* Check constraint */
        struct { AstNode *condition; char *constraint_name; Deferrability deferrability; } check_constraint;

        /* Table constraint */
        struct { char *constraint_name; AstNode *constraint; } table_constraint;

        /* CREATE VIEW */
        struct { AstNode *name; AstList *columns; AstNode *query; bool with_check; bool is_recursive; } create_view;

        /* DROP TABLE / DROP VIEW */
        struct { AstNode *name; bool if_exists; bool cascade; } drop_stmt;

        /* ALTER TABLE */
        struct { AstNode *table; AstList *actions; } alter_table;

        /* ALTER TABLE action */
        struct { const char *action_type; AstNode *target; AstNode *value; } alter_action;

        /* CREATE SCHEMA */
        struct { char *name; char *authorization; } create_schema;

        /* DROP SCHEMA */
        struct { char *name; bool cascade; } drop_schema;

        /* CREATE DOMAIN */
        struct { char *name; AstNode *data_type; AstNode *default_val; AstNode *check; } create_domain;

        /* ALTER DOMAIN */
        struct { char *name; const char *action_type; AstNode *value; } alter_domain;

        /* DROP DOMAIN */
        struct { char *name; bool cascade; } drop_domain;

        /* CREATE CHARACTER SET: CREATE CHARACTER SET name AS GET charset_source [COLLATE collation] */
        struct { char *name; char *source_charset; char *collation; } create_charset;

        /* DROP CHARACTER SET */
        struct { char *name; bool cascade; } drop_charset;

        /* CREATE COLLATION: CREATE COLLATION name FOR charset FROM existing [PAD SPACE | NO PAD] */
        struct { char *name; char *for_charset; char *from_collation; bool pad_space; } create_collation;

        /* DROP COLLATION */
        struct { char *name; bool cascade; } drop_collation;

        /* CREATE TRANSLATION: CREATE TRANSLATION name FOR source_charset TO target_charset FROM translation_source */
        struct { char *name; char *source_charset; char *target_charset; char *from_translation; } create_translation;

        /* DROP TRANSLATION */
        struct { char *name; bool cascade; } drop_translation;

        /* CREATE TYPE (structured types) */
        struct {
            AstNode *name;          /* type name (qualified) */
            AstNode *under_type;    /* supertype (NULL if none) */
            AstList *attributes;    /* list of AST_ATTRIBUTE_DEF */
            bool is_instantiable;   /* INSTANTIABLE (true by default) */
            bool is_final;          /* FINAL (true by default) */
        } create_type;

        /* Attribute definition for CREATE TYPE */
        struct {
            char *name;             /* attribute name */
            AstNode *data_type;     /* attribute type */
        } attribute_def;

        /* ALTER TYPE: ADD ATTRIBUTE or DROP ATTRIBUTE */
        struct {
            AstNode *type_name;     /* type being altered */
            const char *action;     /* "ADD ATTRIBUTE" or "DROP ATTRIBUTE" */
            char *attr_name;        /* attribute name (for DROP) */
            AstNode *attr_def;      /* attribute definition (for ADD) */
            bool cascade;           /* CASCADE or RESTRICT */
        } alter_type;

        /* DROP TYPE */
        struct { AstNode *name; bool cascade; } drop_type;

        /* CREATE CAST */
        struct {
            AstNode *source_type;   /* source data type */
            AstNode *target_type;   /* target data type */
            AstNode *function_name; /* NULL for WITHOUT FUNCTION */
            bool as_assignment;     /* AS ASSIGNMENT specified */
        } create_cast;

        /* DROP CAST */
        struct {
            AstNode *source_type;   /* source data type */
            AstNode *target_type;   /* target data type */
            bool cascade;           /* CASCADE or RESTRICT */
        } drop_cast;

        /* CREATE ASSERTION */
        struct {
            AstNode *name;          /* assertion name (qualified_name) */
            AstNode *check_expr;    /* CHECK search condition */
        } create_assertion;

        /* DROP ASSERTION */
        struct {
            AstNode *name;          /* assertion name */
            bool cascade;           /* CASCADE or RESTRICT */
        } drop_assertion;

        /* MATCH predicate */
        struct {
            AstNode *row_expr;      /* row expression */
            AstNode *subquery;      /* subquery to match against */
            bool is_unique;         /* UNIQUE specified */
            MatchType match_type;   /* SIMPLE, PARTIAL, or FULL */
        } match_pred;

        /* GET DIAGNOSTICS */
        struct {
            bool is_exception;          /* GET DIAGNOSTICS EXCEPTION */
            AstNode *exception_number;  /* exception number (for EXCEPTION) */
            AstList *items;             /* list of diagnostics items */
        } get_diagnostics;

        /* Diagnostics item (target = item_name) */
        struct {
            char *target_var;       /* target variable */
            char *item_name;        /* diagnostic item name (ROW_COUNT, etc.) */
        } diagnostics_item;

        /* CREATE INDEX */
        struct { char *name; AstNode *table; AstList *columns; bool is_unique; } create_index;

        /* Cursor statements */
        struct {
            char *name;
            AstNode *query;
            bool is_scroll;
            bool is_insensitive;
            bool with_hold;
        } declare_cursor;
        struct {
            char *name;
            char *stmt_name;
            bool is_scroll;
            bool is_insensitive;
        } allocate_cursor;
        struct { char *name; } open_cursor;
        struct {
            char *cursor_name;
            const char *orientation;
            AstNode *offset;
            AstList *targets;
        } fetch;
        struct { char *name; } close_cursor;

        /* GRANT/REVOKE */
        struct {
            AstList *privileges;
            AstNode *object_type;
            AstNode *object_name;
            AstList *grantees;
            bool with_grant_option;
        } grant;
        struct {
            bool grant_option_for;
            AstList *privileges;
            AstNode *object_type;
            AstNode *object_name;
            AstList *grantees;
            bool cascade;
        } revoke;
        struct {
            const char *priv_type;
            AstList *columns;
        } privilege;
        struct {
            char *name;
            bool with_admin;
        } create_role;
        struct {
            char *name;
        } drop_role;

        /* Triggers */
        struct {
            char *name;
            const char *timing;      /* BEFORE, AFTER, INSTEAD OF */
            const char *event;       /* INSERT, DELETE, UPDATE */
            AstNode *table;
            AstList *update_columns; /* columns for UPDATE OF */
            AstList *referencing;    /* transition tables */
            bool for_each_row;
            AstNode *when_condition;
            AstNode *action;
        } create_trigger;
        struct {
            char *name;
        } drop_trigger;

        /* Procedures and Functions */
        struct {
            char *name;
            AstList *params;
            AstList *characteristics;
            AstNode *body;
        } create_procedure;
        struct {
            char *name;
            AstList *params;
            AstNode *return_type;
            AstList *characteristics;
            AstNode *body;
        } create_function;
        struct {
            char *name;
            bool cascade;
        } drop_procedure;
        struct {
            char *name;
            bool cascade;
        } drop_function;
        /* ALTER ROUTINE: ALTER {PROCEDURE|FUNCTION} name characteristic ... [RESTRICT] */
        struct {
            char *name;
            AstList *characteristics;
            bool has_restrict;
        } alter_routine;
        /* CREATE ORDERING: CREATE ORDERING FOR type ORDER FULL BY ... */
        struct {
            char *type_name;
            char *ordering_type;  /* "EQUALS" or "FULL" */
            char *order_by;       /* "RELATIVE WITH", "MAP WITH", "STATE" */
            char *routine_name;   /* comparison routine name */
        } create_ordering;
        /* DROP ORDERING: DROP ORDERING FOR type [CASCADE|RESTRICT] */
        struct {
            char *type_name;
            bool cascade;
        } drop_ordering;
        /* ROW type definition: ROW(field1 type1, field2 type2, ...) */
        struct {
            AstList *fields;      /* list of field definitions */
        } row_type;
        /* REF type: REF(type) [SCOPE table] */
        struct {
            char *ref_type;       /* referenced type name */
            char *scope_table;    /* SCOPE table (optional) */
        } ref_type;
        /* DEREF function: DEREF(ref_expr) */
        struct {
            AstNode *expr;
        } deref_func;
        /* Method invocation: expr.method_name([args]) */
        struct {
            AstNode *object;
            char *method_name;
            AstList *args;
        } method_invocation;
        /* Static method: Type::method_name([args]) */
        struct {
            char *type_name;
            char *method_name;
            AstList *args;
        } static_method;
        /* NEW: NEW constructor_name([args]) */
        struct {
            char *constructor_name;
            AstList *args;
        } new_expr;
        /* Dereference operator: expr -> attr */
        struct {
            AstNode *expr;
            char *attr_name;
        } dereference_op;
        /* CREATE MODULE */
        struct {
            char *module_name;
            char *charset;      /* NAMES ARE charset */
            char *schema_name;  /* SCHEMA default_schema */
            AstNode *path_spec;
            AstList *contents;  /* list of routines */
        } create_module;
        /* DROP MODULE */
        struct {
            char *module_name;
            bool cascade;
        } drop_module;
        /* CREATE TRANSFORM */
        struct {
            AstNode *type_name;
            AstList *transform_groups;
        } create_transform;
        /* DROP TRANSFORM */
        struct {
            bool drop_all;      /* DROP TRANSFORMS ALL or specific group */
            char *group_name;   /* if not drop_all */
            AstNode *type_name;
            bool cascade;
        } drop_transform;
        /* Transform group: group_name (to_sql, from_sql) */
        struct {
            char *group_name;
            AstList *elements;  /* list of transform elements */
        } transform_group;
        /* Transform element: TO SQL WITH routine or FROM SQL WITH routine */
        struct {
            bool to_sql;        /* true = TO SQL, false = FROM SQL */
            AstNode *routine;   /* specific routine designator */
        } transform_element;
        /* FREE LOCATOR / HOLD LOCATOR */
        struct {
            AstList *locators;  /* list of locator references */
        } locator_stmt;
        /* Array subscript: array_expr[index] */
        struct {
            AstNode *array;
            AstNode *index;
        } array_subscript;
        /* Array constructor: ARRAY[elem1, elem2, ...] */
        struct {
            AstList *elements;
        } array_constructor;
        /* UNNEST: UNNEST(collection) [WITH ORDINALITY] */
        struct {
            AstNode *collection;
            bool with_ordinality;
        } unnest;
        struct {
            const char *mode;  /* IN, OUT, INOUT */
            char *name;
            AstNode *data_type;
        } param_decl;
        struct {
            AstNode *routine_name;
            AstList *args;
        } call_stmt;
        struct {
            AstNode *expr;
        } return_stmt;

        /* Control Flow */
        struct {
            AstNode *condition;
            AstNode *then_body;
            AstList *elseif_clauses;
            AstNode *else_body;
        } if_stmt;
        struct {
            AstNode *condition;
            AstNode *body;
        } elseif_clause;
        struct {
            char *label;
            AstNode *body;
        } loop_stmt;
        struct {
            char *label;
            AstNode *condition;
            AstNode *body;
        } while_stmt;
        struct {
            char *label;
            AstNode *body;
            AstNode *condition;
        } repeat_stmt;
        struct {
            char *label;
        } leave_stmt;
        struct {
            char *label;
        } iterate_stmt;
        struct {
            const char *handler_type;  /* CONTINUE, EXIT, UNDO */
            AstList *conditions;
            AstNode *action;
        } declare_handler;
        struct {
            char *condition_name;
            char *sqlstate;
        } signal_stmt;
        struct {
            char *condition_name;
            char *sqlstate;
        } resignal_stmt;

        /* Window functions */
        struct {
            char *func_name;
            AstList *args;
            AstNode *filter;
            AstNode *window_spec;
        } window_func;
        struct {
            char *window_name;
            AstNode *partition;
            AstNode *order_by;
            AstNode *frame;
        } window_spec;
        struct {
            AstList *exprs;
        } partition_by;
        struct {
            const char *units;  /* ROWS, RANGE, GROUPS */
            AstNode *start_bound;
            AstNode *end_bound;
            const char *exclusion;  /* CURRENT ROW, GROUP, TIES, NO OTHERS */
        } frame_clause;
        struct {
            const char *bound_type;  /* UNBOUNDED PRECEDING, CURRENT ROW, etc. */
            AstNode *offset;
        } frame_bound;
        struct {
            char *name;
            AstNode *window_spec;
        } window_def;

        /* Transaction statements */
        struct { char *savepoint_name; } savepoint;
        struct { bool and_chain; } commit;
        struct { bool and_chain; char *savepoint_name; } rollback;

        /* Session statements */
        struct { char *value; } set_schema;
        struct { char *value; } set_catalog;
        struct { char *role_name; bool is_none; } set_role;
        struct { AstNode *interval_expr; bool is_local; } set_time_zone;
        struct { char *value; } set_names;
        struct { char *value; } set_path;
        struct { char *value; } set_session_auth;
        struct { AstList *constraint_names; bool is_all; bool is_deferred; } set_constraints;

        /* SET TRANSACTION: isolation level, access mode, optional LOCAL */
        struct {
            bool is_local;
            bool has_isolation_level;
            IsolationLevel isolation_level;
            bool has_access_mode;
            TxAccessMode access_mode;
            AstNode *diagnostics_size;  /* NULL if not specified */
        } set_transaction;

        /* CONNECT TO: server [AS connection_name] [USER username] */
        struct {
            char *server;           /* server name or DEFAULT if is_default */
            char *connection_name;  /* optional connection name */
            char *username;         /* optional user name */
            bool is_default;        /* true if CONNECT TO DEFAULT */
        } connect_stmt;

        /* DISCONNECT: connection_name | ALL | CURRENT | DEFAULT */
        struct {
            char *connection_name;  /* connection name, or NULL if ALL/CURRENT/DEFAULT */
            bool is_all;
            bool is_current;
            bool is_default;
        } disconnect_stmt;

        /* SET CONNECTION: connection_name | DEFAULT */
        struct {
            char *connection_name;  /* connection name, or NULL if DEFAULT */
            bool is_default;
        } set_connection;

        /* FOR statement */
        struct {
            char *label;
            char *loop_var;
            char *cursor_name;
            bool is_insensitive;
            bool is_sensitive;
            AstNode *query;
            AstNode *body;
        } for_stmt;

        /* CASE statement (distinct from CASE expression) */
        struct {
            bool is_simple;
            AstNode *operand;           /* For simple CASE, the expression being tested */
            AstList *when_clauses;      /* List of when clauses */
            AstNode *else_body;         /* Statement list for ELSE */
        } case_stmt;

        /* PSM local variable declaration: DECLARE var type [DEFAULT expr] */
        struct {
            char *name;
            AstNode *data_type;
            AstNode *default_val;
        } declare_var;

        /* PSM variable assignment: SET var = expr */
        struct {
            char *name;
            AstNode *value;
        } set_var;

        /* Statement list */
        struct { AstList *stmts; } stmt_list;

        /* Dynamic SQL */
        /* PREPARE: PREPARE stmt_name FROM string_expr */
        struct {
            char *stmt_name;
            AstNode *sql_expr;
        } prepare_stmt;

        /* EXECUTE: EXECUTE stmt_name [INTO targets] [USING sources] */
        struct {
            char *stmt_name;
            AstList *into_targets;
            AstList *using_sources;
        } execute_stmt;

        /* EXECUTE IMMEDIATE: EXECUTE IMMEDIATE sql_expr */
        struct {
            AstNode *sql_expr;
            AstList *into_targets;
            AstList *using_sources;
        } execute_immediate;

        /* DEALLOCATE PREPARE: DEALLOCATE PREPARE stmt_name */
        struct {
            char *stmt_name;
        } deallocate_prepare;

        /* DESCRIBE: DESCRIBE [INPUT|OUTPUT] stmt_name USING [SQL] DESCRIPTOR descriptor */
        struct {
            char *stmt_name;
            char *descriptor_name;
            bool is_input;  /* true for INPUT, false for OUTPUT */
        } describe_stmt;

        /* ALLOCATE DESCRIPTOR: ALLOCATE [SQL] DESCRIPTOR name [WITH MAX count] */
        struct {
            char *descriptor_name;
            AstNode *max_count;
        } allocate_descriptor;

        /* DEALLOCATE DESCRIPTOR: DEALLOCATE [SQL] DESCRIPTOR name */
        struct {
            char *descriptor_name;
        } deallocate_descriptor;

        /* SET DESCRIPTOR: SET [SQL] DESCRIPTOR name VALUE item_number assignments */
        struct {
            char *descriptor_name;
            AstNode *item_number;
            AstList *assignments;
        } set_descriptor;

        /* GET DESCRIPTOR: GET [SQL] DESCRIPTOR name target = header_item / VALUE item_number targets */
        struct {
            char *descriptor_name;
            AstNode *item_number;       /* NULL for header items like COUNT */
            AstList *assignments;       /* target = item pairs */
        } get_descriptor;

    } data;
};

/* ========== Arena & Memory Management ========== */

char *ast_strdup(const char *s);
char *ast_qualified_name_join(const AstNode *qn);
void ast_free(AstNode *node);
void ast_free_all(void);

/* ========== List Functions ========== */

AstList *ast_list_new(void);
void ast_list_append(AstList *list, AstNode *node);
void ast_list_append_list(AstList *list, AstList *other);
AstList *ast_list_single(AstNode *node);

/* ========== Literal Constructors ========== */

AstNode *ast_int_lit(long long value);
AstNode *ast_decimal_lit(double value);
AstNode *ast_string_lit(const char *value);
AstNode *ast_bool_lit(bool value);
AstNode *ast_null_lit(void);
AstNode *ast_date_lit(const char *value);
AstNode *ast_time_lit(const char *value);
AstNode *ast_timestamp_lit(const char *value);
AstNode *ast_interval_lit(const char *value);
AstNode *ast_bit_lit(const char *value);
AstNode *ast_hex_lit(const char *value);
AstNode *ast_param_marker(void);

/* ========== Name Constructors ========== */

AstNode *ast_ident(const char *name);
AstNode *ast_qualified_name(AstList *parts);
AstNode *ast_column_ref(AstList *parts);
AstNode *ast_star(void);
AstNode *ast_qualified_star(AstList *qualifier);

/* ========== Expression Constructors ========== */

AstNode *ast_binop(Operator op, AstNode *left, AstNode *right);
AstNode *ast_unaryop(Operator op, AstNode *operand);
AstNode *ast_between(AstNode *expr, AstNode *low, AstNode *high, bool negated, bool symmetric);
AstNode *ast_in_list(AstNode *expr, AstList *values, bool negated);
AstNode *ast_in_subquery(AstNode *expr, AstNode *subquery, bool negated);
AstNode *ast_like(AstNode *expr, AstNode *pattern, AstNode *escape, bool negated);
AstNode *ast_similar_to(AstNode *expr, AstNode *pattern, AstNode *escape, bool negated);
AstNode *ast_is_null(AstNode *expr, bool negated);
AstNode *ast_is_bool(AstNode *expr, AstKind kind);
AstNode *ast_exists(AstNode *subquery);
AstNode *ast_unique_pred(AstNode *subquery);
AstNode *ast_overlaps(AstNode *left, AstNode *right);
AstNode *ast_quantified_comp(Operator op, QuantifierType quant, AstNode *left, AstNode *subquery);
AstNode *ast_is_distinct_from(AstNode *left, AstNode *right);
AstNode *ast_is_not_distinct_from(AstNode *left, AstNode *right);
AstNode *ast_is_of(AstNode *expr, AstList *type_list, bool negated);
AstNode *ast_treat(AstNode *expr, AstNode *target_type);
AstNode *ast_specifictype(AstNode *expr);

/* ========== Object-Relational Constructors ========== */

AstNode *ast_method_invocation(AstNode *object, const char *method_name, AstList *args);
AstNode *ast_static_method(const char *type_name, const char *method_name, AstList *args);
AstNode *ast_new_expr(const char *constructor_name, AstList *args);
AstNode *ast_dereference_op(AstNode *expr, const char *attr_name);

/* ========== Module/Transform Constructors ========== */

AstNode *ast_create_module(const char *name, const char *charset, const char *schema, AstNode *path, AstList *contents);
AstNode *ast_drop_module(const char *name, bool cascade);
AstNode *ast_create_transform(AstNode *type_name, AstList *transform_groups);
AstNode *ast_drop_transform(bool drop_all, const char *group_name, AstNode *type_name, bool cascade);
AstNode *ast_transform_group(const char *group_name, AstList *elements);
AstNode *ast_transform_element(bool to_sql, AstNode *routine);
AstNode *ast_free_locator(AstList *locators);
AstNode *ast_hold_locator(AstList *locators);

/* ========== CASE Constructors ========== */

AstNode *ast_case_simple(AstNode *operand, AstList *when_clauses, AstNode *else_result);
AstNode *ast_case_searched(AstList *when_clauses, AstNode *else_result);
AstNode *ast_when_clause(AstNode *when_expr, AstNode *then_result);

/* ========== Function Constructors ========== */

AstNode *ast_func_call(const char *name, AstList *args);
AstNode *ast_aggregate(AggregateType agg_type, bool is_distinct, AstNode *expr);
AstNode *ast_cast(AstNode *expr, AstNode *data_type);
AstNode *ast_coalesce(AstList *args);
AstNode *ast_nullif(AstNode *expr1, AstNode *expr2);
AstNode *ast_extract(IntervalField field, AstNode *source);
AstNode *ast_substring(AstNode *str, AstNode *start, AstNode *length);
AstNode *ast_trim(TrimSpec spec, AstNode *trim_char, AstNode *source);
AstNode *ast_position(AstNode *search, AstNode *source);
AstNode *ast_upper(AstNode *expr);
AstNode *ast_lower(AstNode *expr);
AstNode *ast_char_length(AstNode *expr);
AstNode *ast_octet_length(AstNode *expr);
AstNode *ast_bit_length(AstNode *expr);
AstNode *ast_cardinality(AstNode *expr);
AstNode *ast_mod_func(AstNode *dividend, AstNode *divisor);
AstNode *ast_overlay(AstNode *str, AstNode *placement, AstNode *start, AstNode *length);
AstNode *ast_convert(AstNode *expr, const char *conversion_name);
AstNode *ast_translate(AstNode *expr, const char *translation_name);
AstNode *ast_collate(AstNode *expr, const char *collation_name);
AstNode *ast_at_time_zone(AstNode *expr, AstNode *time_zone);
AstNode *ast_at_local(AstNode *expr);

/* ========== Subquery Constructors ========== */

AstNode *ast_subquery(AstNode *query);
AstNode *ast_scalar_subquery(AstNode *query);

/* ========== Query Constructors ========== */

AstNode *ast_query(AstNode *with_clause, AstNode *body, AstNode *order_by);
AstNode *ast_select(bool is_distinct, bool is_all, AstList *items, AstList *into_targets, AstNode *from, AstNode *where, AstNode *group_by, AstNode *having, AstList *window_defs);
AstNode *ast_select_item(AstNode *expr, const char *alias);
AstNode *ast_from(AstList *tables);
AstNode *ast_table_ref(AstNode *table, const char *alias, AstList *column_aliases, bool is_only);
AstNode *ast_derived_table(AstNode *subquery, const char *alias, AstList *column_aliases);
AstNode *ast_lateral(AstNode *subquery);
AstNode *ast_join(JoinType join_type, AstNode *left, AstNode *right, AstNode *condition);
AstNode *ast_join_using(AstList *columns);
AstNode *ast_join_on(AstNode *condition);
AstNode *ast_where(AstNode *condition);
AstNode *ast_group_by(AstList *items);
AstNode *ast_grouping_elem(GroupingType type, AstList *columns);
AstNode *ast_having(AstNode *condition);
AstNode *ast_order_by(AstList *specs);
AstNode *ast_sort_spec(AstNode *expr, bool is_desc, bool nulls_first, bool nulls_last);
AstNode *ast_with(bool is_recursive, AstList *ctes);
AstNode *ast_cte(const char *name, AstList *column_names, AstNode *query);
AstNode *ast_cte_full(const char *name, AstList *column_names, AstNode *query, AstNode *search_clause, AstNode *cycle_clause);
AstNode *ast_search_clause(const char *order, AstList *sort_list, const char *seq_col);
AstNode *ast_cycle_clause(AstList *columns, const char *mark_col, AstNode *mark_val, AstNode *default_val, const char *path_col);
AstNode *ast_set_op(SetOpType op_type, bool is_all, bool is_corresponding, AstList *corresponding_columns, AstNode *left, AstNode *right);
AstNode *ast_values(AstList *rows);
AstNode *ast_row(AstList *exprs);

/* ========== DML Constructors ========== */

AstNode *ast_insert(AstNode *table, AstList *columns, AstNode *source);
AstNode *ast_update(AstNode *table, const char *alias, AstList *set_clauses, AstNode *where, const char *cursor_name, bool is_only);
AstNode *ast_set_clause(AstNode *column, AstNode *value);
AstNode *ast_delete(AstNode *table, const char *alias, AstNode *where, const char *cursor_name, bool is_only);
AstNode *ast_default_values(void);

/* ========== DDL Constructors ========== */

AstNode *ast_create_table(AstNode *name, AstList *elements, bool is_temp, bool is_global);
AstNode *ast_column_def(const char *name, AstNode *data_type, AstList *constraints);
AstNode *ast_data_type(DataTypeKind type_kind, int precision, int scale, bool with_tz, AstNode *interval_qual);
AstNode *ast_data_type_array(AstNode *element_type, int array_size);
AstNode *ast_interval_qual(IntervalField start_field, IntervalField end_field, int precision, int frac_precision);
AstNode *ast_not_null_constraint(void);
AstNode *ast_default_clause(AstNode *value);
AstNode *ast_primary_key(AstList *columns, const char *constraint_name, Deferrability deferrability);
AstNode *ast_unique_constraint(AstList *columns, const char *constraint_name, Deferrability deferrability);
AstNode *ast_foreign_key(AstList *columns, AstNode *ref_table, AstList *ref_columns, MatchType match_type, RefAction on_delete, RefAction on_update, const char *constraint_name, Deferrability deferrability);
AstNode *ast_references(AstNode *ref_table, AstList *ref_columns, MatchType match_type, RefAction on_delete, RefAction on_update, Deferrability deferrability);
AstNode *ast_check_constraint(AstNode *condition, const char *constraint_name, Deferrability deferrability);
AstNode *ast_table_constraint(const char *name, AstNode *constraint);

AstNode *ast_create_view(AstNode *name, AstList *columns, AstNode *query, bool with_check, bool is_recursive);
AstNode *ast_drop_table(AstNode *name, bool if_exists, bool cascade);
AstNode *ast_drop_view(AstNode *name, bool if_exists, bool cascade);
AstNode *ast_create_index(const char *name, AstNode *table, AstList *columns, bool is_unique);
AstNode *ast_drop_index(const char *name, bool if_exists);

/* ALTER TABLE */
AstNode *ast_alter_table(AstNode *table, AstList *actions);
AstNode *ast_alter_action(const char *action_type, AstNode *target, AstNode *value);

/* Schema */
AstNode *ast_create_schema(const char *name, const char *authorization);
AstNode *ast_drop_schema(const char *name, bool cascade);

/* Domain */
AstNode *ast_create_domain(const char *name, AstNode *data_type, AstNode *default_val, AstNode *check);
AstNode *ast_alter_domain(const char *name, const char *action_type, AstNode *value);
AstNode *ast_drop_domain(const char *name, bool cascade);

/* Character Set, Collation, Translation */
AstNode *ast_create_charset(const char *name, const char *source_charset, const char *collation);
AstNode *ast_drop_charset(const char *name, bool cascade);
AstNode *ast_create_collation(const char *name, const char *for_charset, const char *from_collation, bool pad_space);
AstNode *ast_drop_collation(const char *name, bool cascade);
AstNode *ast_create_translation(const char *name, const char *source_charset, const char *target_charset, const char *from_translation);
AstNode *ast_drop_translation(const char *name, bool cascade);

/* User-defined types */
AstNode *ast_create_type(AstNode *name, AstNode *under_type, AstList *attributes,
                         bool is_instantiable, bool is_final);
AstNode *ast_attribute_def(const char *name, AstNode *data_type);
AstNode *ast_alter_type_add(AstNode *type_name, AstNode *attr_def);
AstNode *ast_alter_type_drop(AstNode *type_name, const char *attr_name, bool cascade);
AstNode *ast_drop_type(AstNode *name, bool cascade);
AstNode *ast_create_cast(AstNode *source_type, AstNode *target_type, AstNode *function_name, bool as_assignment);
AstNode *ast_drop_cast(AstNode *source_type, AstNode *target_type, bool cascade);

/* Assertions */
AstNode *ast_create_assertion(AstNode *name, AstNode *check_expr);
AstNode *ast_drop_assertion(AstNode *name, bool cascade);

/* MATCH predicate */
AstNode *ast_match_pred(AstNode *row_expr, AstNode *subquery, bool is_unique, MatchType match_type);

/* GET DIAGNOSTICS */
AstNode *ast_get_diagnostics(bool is_exception, AstNode *exception_number, AstList *items);
AstNode *ast_diagnostics_item(const char *target_var, const char *item_name);

/* Cursor */
AstNode *ast_declare_cursor(const char *name, AstNode *query, bool is_scroll, bool is_insensitive, bool with_hold);
AstNode *ast_allocate_cursor(const char *name, const char *stmt_name, bool is_scroll, bool is_insensitive);
AstNode *ast_open_cursor(const char *name);
AstNode *ast_fetch(const char *cursor_name, const char *orientation, AstNode *offset, AstList *targets);
AstNode *ast_close_cursor(const char *name);

/* GRANT/REVOKE */
AstNode *ast_grant(AstList *privileges, AstNode *object_type, AstNode *object_name, AstList *grantees, bool with_grant_option);
AstNode *ast_revoke(bool grant_option_for, AstList *privileges, AstNode *object_type, AstNode *object_name, AstList *grantees, bool cascade);
AstNode *ast_privilege(const char *priv_type, AstList *columns);
AstNode *ast_create_role(const char *name, bool with_admin);
AstNode *ast_drop_role(const char *name);

/* Triggers */
AstNode *ast_create_trigger(const char *name, const char *timing, const char *event,
                            AstNode *table, AstList *update_columns, AstList *referencing,
                            bool for_each_row, AstNode *when_condition, AstNode *action);
AstNode *ast_drop_trigger(const char *name);

/* Procedures and Functions */
AstNode *ast_create_procedure(const char *name, AstList *params, AstList *characteristics, AstNode *body);
AstNode *ast_create_function(const char *name, AstList *params, AstNode *return_type, AstList *characteristics, AstNode *body);
AstNode *ast_drop_procedure(const char *name, bool cascade);
AstNode *ast_drop_function(const char *name, bool cascade);
AstNode *ast_alter_routine(const char *name, AstList *characteristics, bool has_restrict);
AstNode *ast_create_ordering(const char *type_name, const char *ordering_type, const char *order_by, const char *routine_name);
AstNode *ast_drop_ordering(const char *type_name, bool cascade);
AstNode *ast_row_type(AstList *fields);
AstNode *ast_ref_type(const char *ref_type, const char *scope_table);
AstNode *ast_deref(AstNode *expr);
AstNode *ast_array_subscript(AstNode *array, AstNode *index);
AstNode *ast_array_constructor(AstList *elements);
AstNode *ast_unnest(AstNode *collection, bool with_ordinality);
AstNode *ast_param_decl(const char *mode, const char *name, AstNode *data_type);
AstNode *ast_call_stmt(AstNode *routine_name, AstList *args);
AstNode *ast_return_stmt(AstNode *expr);

/* Control Flow */
AstNode *ast_if_stmt(AstNode *condition, AstNode *then_body, AstList *elseif_clauses, AstNode *else_body);
AstNode *ast_elseif_clause(AstNode *condition, AstNode *body);
AstNode *ast_loop_stmt(const char *label, AstNode *body);
AstNode *ast_while_stmt(const char *label, AstNode *condition, AstNode *body);
AstNode *ast_repeat_stmt(const char *label, AstNode *body, AstNode *condition);
AstNode *ast_leave_stmt(const char *label);
AstNode *ast_iterate_stmt(const char *label);
AstNode *ast_declare_handler(const char *handler_type, AstList *conditions, AstNode *action);
AstNode *ast_signal_stmt(const char *condition_name, const char *sqlstate);
AstNode *ast_resignal_stmt(const char *condition_name, const char *sqlstate);

/* ========== Window Function Constructors ========== */
AstNode *ast_window_func(const char *func_name, AstList *args, AstNode *filter, AstNode *window_spec);
AstNode *ast_window_spec(const char *window_name, AstNode *partition, AstNode *order_by, AstNode *frame);
AstNode *ast_partition_by(AstList *exprs);
AstNode *ast_frame_clause(const char *units, AstNode *start_bound, AstNode *end_bound, const char *exclusion);
AstNode *ast_frame_bound(const char *bound_type, AstNode *offset);
AstNode *ast_window_def(const char *name, AstNode *window_spec);

/* ========== Transaction Constructors ========== */

AstNode *ast_commit(bool and_chain);
AstNode *ast_rollback(bool and_chain, const char *savepoint_name);
AstNode *ast_savepoint(const char *name);
AstNode *ast_release_savepoint(const char *name);
AstNode *ast_start_transaction(void);

/* ========== Session Statement Constructors ========== */

AstNode *ast_set_schema(const char *value);
AstNode *ast_set_catalog(const char *value);
AstNode *ast_set_role(const char *role_name, bool is_none);
AstNode *ast_set_time_zone(AstNode *interval_expr, bool is_local);
AstNode *ast_set_names(const char *value);
AstNode *ast_set_path(const char *value);
AstNode *ast_set_session_authorization(const char *value);
AstNode *ast_set_constraints(AstList *constraint_names, bool is_all, bool is_deferred);
AstNode *ast_set_transaction(bool is_local, bool has_isolation, IsolationLevel iso,
                              bool has_access, TxAccessMode access, AstNode *diag_size);

/* ========== Connection Statement Constructors ========== */

AstNode *ast_connect(const char *server, const char *connection_name, const char *username, bool is_default);
AstNode *ast_disconnect(const char *connection_name, bool is_all, bool is_current, bool is_default);
AstNode *ast_set_connection(const char *connection_name, bool is_default);

/* ========== PSM Statement Constructors ========== */

AstNode *ast_for_stmt(const char *label, const char *loop_var, const char *cursor_name,
                      bool is_insensitive, bool is_sensitive, AstNode *query, AstNode *body);
AstNode *ast_case_stmt(bool is_simple, AstNode *operand, AstList *when_clauses, AstNode *else_body);
AstNode *ast_declare_var(const char *name, AstNode *data_type, AstNode *default_val);
AstNode *ast_set_var(const char *name, AstNode *value);

/* ========== Dynamic SQL Constructors ========== */

AstNode *ast_prepare(const char *stmt_name, AstNode *sql_expr);
AstNode *ast_execute(const char *stmt_name, AstList *into_targets, AstList *using_sources);
AstNode *ast_execute_immediate(AstNode *sql_expr, AstList *into_targets, AstList *using_sources);
AstNode *ast_deallocate_prepare(const char *stmt_name);
AstNode *ast_describe(const char *stmt_name, const char *descriptor_name, bool is_input);
AstNode *ast_allocate_descriptor(const char *descriptor_name, AstNode *max_count);
AstNode *ast_deallocate_descriptor(const char *descriptor_name);
AstNode *ast_set_descriptor(const char *descriptor_name, AstNode *item_number, AstList *assignments);
AstNode *ast_get_descriptor(const char *descriptor_name, AstNode *item_number, AstList *assignments);

/* ========== Top-level Constructors ========== */

AstNode *ast_script(AstList *stmts);
AstNode *ast_stmt_list(AstList *stmts);
AstNode *ast_empty_stmt(void);

/* ========== Debug & Visualization ========== */

void ast_print(AstNode *node, int indent);
void ast_print_dot(AstNode *root);
const char *ast_kind_name(AstKind kind);
const char *op_name(Operator op);
const char *join_type_name(JoinType jt);
const char *setop_name(SetOpType st);
const char *datatype_name(DataTypeKind dt);
const char *aggregate_name(AggregateType at);
const char *interval_field_name(IntervalField f);

#endif /* SQL99_AST_H */
