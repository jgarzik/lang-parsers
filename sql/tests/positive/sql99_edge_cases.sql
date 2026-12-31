-- sql99_edge_cases.sql - Edge cases fixed during the SQL:1999 audit

/* Nested block comments per ISO/IEC 9075-2:1999 section 5.2:
   /* inner comment /* doubly nested */ still inside outer */
   comment closes cleanly here. */

-- Case-insensitive keywords and non-reserved keywords as identifiers
select key, role, schema, view, action, size, zone, work, input, output
from session_log
where status is not distinct from 'ok';

-- SELECT *, a and qualified star alongside expressions
SELECT *, t.id, t.* FROM items t;

-- Parenthesized set operations and INTERSECT precedence
(SELECT a FROM t1 UNION SELECT a FROM t2) INTERSECT SELECT a FROM t3;
SELECT a FROM t1 UNION (SELECT a FROM t2 EXCEPT SELECT a FROM t3);

-- LIKE and SIMILAR TO with concatenated pattern expressions
SELECT name FROM users
WHERE name LIKE prefix || '%' ESCAPE '\'
  AND code SIMILAR TO '[A-Z]+' || suffix ESCAPE '!';

-- AT TIME ZONE binding tighter than AND / comparisons
SELECT ts AT TIME ZONE 'UTC' AS utc_ts
FROM events
WHERE ts AT TIME ZONE 'UTC' >= TIMESTAMP '2025-01-01 00:00:00'
  AND flag = TRUE;

-- Chained method invocation and SPECIFICTYPE on qualified columns
SELECT t.addr.format_city(), t.addr.SPECIFICTYPE
FROM customers t;

-- Dynamic parameter markers (?) and signed INTERVAL literals
SELECT * FROM orders
WHERE customer_id = ?
  AND created_at >= CURRENT_TIMESTAMP + INTERVAL -'7' DAY(2);

-- CREATE VIEW over UNNEST with WITH CHECK OPTION (tests lookahead disambiguation)
CREATE VIEW active_tags AS
SELECT * FROM UNNEST(tag_list)
WITH CHECK OPTION;

CREATE VIEW numbered_tags AS
SELECT * FROM UNNEST(tag_list) WITH ORDINALITY AS t(val, pos)
WITH LOCAL CHECK OPTION;

-- Column constraints combining CHECK/PK/UNIQUE with NOT NULL and NOT DEFERRABLE
CREATE TABLE strict_items (
    id      INTEGER PRIMARY KEY NOT DEFERRABLE,
    code    VARCHAR(16) UNIQUE NOT DEFERRABLE NOT NULL,
    qty     INTEGER CHECK (qty >= 0) NOT NULL,
    bits    BIT VARYING(32),
    ts      TIMESTAMP(6) WITH TIME ZONE,
    scores  INTEGER ARRAY[10],
    home    address_t
);

-- UPDATE and DELETE with correlation aliases
UPDATE strict_items s SET qty = s.qty + 1 WHERE s.id = ?;
DELETE FROM strict_items s WHERE s.qty = 0;

-- Qualified procedure/function/module DDL (verifies no union type-punning UB)
CREATE PROCEDURE hr.bump_salary(IN emp_id INTEGER)
BEGIN
    DECLARE delta DECIMAL(10, 2) DEFAULT 500.00;
    SET delta = delta * 1.1;
    UPDATE employees SET salary = salary + delta WHERE id = emp_id;
END;

CREATE FUNCTION hr.get_ts() RETURNS TIMESTAMP(3) WITH TIME ZONE
RETURN CURRENT_TIMESTAMP;

DROP PROCEDURE hr.bump_salary CASCADE;
DROP FUNCTION hr.get_ts RESTRICT;

CREATE MODULE app.billing_mod
    CREATE FUNCTION app.zero() RETURNS INTEGER RETURN 0;
END MODULE;
DROP MODULE app.billing_mod CASCADE;

-- Sensitive and asensitive cursors
DECLARE c_sens SENSITIVE CURSOR FOR SELECT id FROM strict_items;
DECLARE c_asens ASENSITIVE CURSOR FOR SELECT id FROM strict_items;
