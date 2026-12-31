# SQL:1999 parser

Portable POSIX `lex`/`yacc` lexer and LALR(1) parser for SQL:1999
(ISO/IEC 9075:1999) covering Core SQL, recursive CTEs, OLAP window functions,
object-relational types, SQL/PSM routines, and dynamic SQL. The grammar builds
with **0 shift/reduce** and **0 reduce/reduce** conflicts.

## Quick start

Build and run standalone from this directory:

```sh
yacc -d sql99.y
lex sql.l
cc -std=c99 -D_POSIX_C_SOURCE=200809L -O2 -o parser lex.yy.c y.tab.c ast.c

./parser examples/analytics_olap.sql
./parser --ast examples/recursive_bom.sql
./parser --dot examples/psm_and_udt.sql | dot -Tsvg -o ast.svg
./parser --tokens examples/analytics_olap.sql
```

Or build from the repository root with `make sql`.

## Architecture

```text
  .sql source ──> sql.l (yylex_raw) ──> 1-token lookahead yylex()
                       │                         │
                 binary-search              merges WITH+ORDINALITY,
                 keyword table              WITH+TIME, NOT+DEFERRABLE
                                                 │
                                                 v
                                       sql99.y (LALR(1) parser)
                                                 │
                                                 v
                                       ast.c (arena AST + DOT)
```

### Key design choices

- **1-token lookahead wrapper (`base_yylex` pattern)**: SQL is almost
  LALR(1), except for three two-keyword phrases that collide with surrounding
  clauses at 1-token lookahead: `WITH ORDINALITY` vs. `CREATE VIEW ... WITH
  CHECK OPTION`, `WITH TIME ZONE` vs. `RETURNS TIMESTAMP WITH cte AS ...`,
  and `NOT DEFERRABLE` vs. `NOT NULL` in column constraints. Following
  PostgreSQL's `base_yylex` technique, `yylex()` peeks one token ahead on
  `KW_WITH` and `KW_NOT` to emit `KW_WITH_ORDINALITY`, `KW_WITH_TIME`, and
  `KW_NOT_DEFERRABLE` across arbitrary whitespace and comments.
- **Layered expression hierarchy**: Expressions separate boolean connectives
  (`scalar_expr`), predicates (`bool_pri`, `predicate`), arithmetic/concat
  (`bit_expr`), time-zone conversions (`at_expr`), and postfix operations
  (`postfix_expr`). This keeps `a BETWEEN b AND c AND d`,
  `ts AT TIME ZONE 'UTC' AND flag`, `name LIKE prefix || '%'`, and
  `t.col.method(args)` unambiguous.
- **ISO set-operation precedence**: `query_term` binds `INTERSECT` more
  tightly than `UNION` and `EXCEPT` in `query_body` (ISO/IEC 9075-2:1999
  section 7.11), while `paren_query` separates parenthesized set operands
  from scalar subqueries to prevent a reduce/reduce conflict on
  `((SELECT 1))`.
- **Nested block comments and strict lexical errors**: `sql.l` tracks block
  comment nesting depth (ISO/IEC 9075-2:1999 section 5.2), grows string and
  delimited-identifier buffers dynamically, rejects empty `""` identifiers,
  invalid bit/hex literals, malformed numbers (`123abc`), and unterminated
  strings or comments at EOF via `yywrap()`.
- **Arena-backed AST**: `ast.c` allocates all AST nodes, list headers, and
  token strings in a bump-allocated arena freed by `ast_free_all()`, ensuring
  zero memory leaks even when syntax errors unwind the parser stack.

## Scope and departures

- **Supported**: Core SQL:1999 DDL/DML/queries, `WITH RECURSIVE` with
  `SEARCH`/`CYCLE`, OLAP window functions (`OVER`, `FILTER`, named `WINDOW`),
  `ROLLUP`/`CUBE`/`GROUPING SETS`, UDTs (`CREATE TYPE ... UNDER`), `REF`/
  `DEREF`/`->`, `ARRAY`/`UNNEST`, SQL/PSM routines and control flow
  (`BEGIN ... END`, `DECLARE`, `SET`, `IF`, `CASE`, `WHILE`, `LOOP`,
  `REPEAT`, `FOR`, handlers), triggers, dynamic SQL (`PREPARE`/`EXECUTE`/
  `DESCRIPTOR`), and transactions.
- **Unsupported**: `UNION JOIN` (deprecated in SQL:2003), `MATCH` outside
  table predicates, and vendor-specific extensions (e.g. `LIMIT`/`OFFSET`,
  `ILIKE`, `RETURNING`).

## Examples and tests

- `examples/analytics_olap.sql`: Window frames, `FILTER`, `ROLLUP`,
  `GROUPING SETS`, and `INTERSECT` precedence.
- `examples/recursive_bom.sql`: Recursive Bill of Materials with `SEARCH`,
  `CYCLE`, `LATERAL`, and `UNNEST ... WITH ORDINALITY`.
- `examples/psm_and_udt.sql`: Structured UDT inheritance, method invocation,
  SQL/PSM procedures/functions, triggers, and transactions.
- `tests/`: Comprehensive suite (`megatest.sql`), targeted `positive/`,
  must-reject `negative/`, and golden `ast/` fixtures.

## References

- ISO/IEC 9075-2:1999 — *Information technology — Database languages — SQL —
  Part 2: Foundation (SQL/Foundation)*
- ISO/IEC 9075-4:1999 — *Part 4: Persistent Stored Modules (SQL/PSM)*
- PostgreSQL parser lookahead (`base_yylex`) and MySQL layered predicate
  hierarchy
