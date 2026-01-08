-- SQL:1999 Comprehensive Syntax Test
-- Tests all major SQL constructs supported by our parser

-- ============================================================================
-- LITERALS
-- ============================================================================

-- Integer literals
SELECT 0;
SELECT 42;
SELECT -17;
SELECT +99;
SELECT 1234567890;

-- Decimal literals
SELECT 3.14;
SELECT -2.718;
SELECT +0.5;
SELECT 123.456789;
SELECT .5;
SELECT 5.;

-- Scientific notation
SELECT 1E10;
SELECT 1e-5;
SELECT 3.14E+2;
SELECT -2.5e3;

-- String literals
SELECT 'hello';
SELECT 'world''s best';
SELECT '';
SELECT 'line1
line2';

-- National character strings
SELECT N'unicode text';

-- Bit strings
SELECT B'0101';
SELECT B'11110000';

-- Hex strings
SELECT X'DEADBEEF';
SELECT X'1a2b3c';

-- Boolean literals
SELECT TRUE;
SELECT FALSE;
SELECT UNKNOWN;

-- NULL literal
SELECT NULL;

-- Date/time literals
SELECT DATE '2024-01-15';
SELECT TIME '13:45:30';
SELECT TIME '09:30:00.123';
SELECT TIMESTAMP '2024-01-15 13:45:30';
SELECT TIMESTAMP '2024-01-15 13:45:30.123456';

-- Interval literals
SELECT INTERVAL '5' DAY;
SELECT INTERVAL '3' MONTH;
SELECT INTERVAL '2-6' YEAR TO MONTH;
SELECT INTERVAL '10:30' HOUR TO MINUTE;
SELECT INTERVAL '1 12:30:45' DAY TO SECOND;

-- ============================================================================
-- IDENTIFIERS AND NAMES
-- ============================================================================

SELECT a;
SELECT foo_bar;
SELECT _underscore;
SELECT CamelCase;
SELECT "Delimited Identifier";
SELECT "with ""quotes""";

-- Qualified names
SELECT schema1.table1.column1;
SELECT t.col;
SELECT s.t.c;

-- ============================================================================
-- ARITHMETIC EXPRESSIONS
-- ============================================================================

SELECT 1 + 2;
SELECT 5 - 3;
SELECT 4 * 6;
SELECT 10 / 2;
SELECT 17 % 5;
SELECT -x;
SELECT +y;
SELECT (a + b) * c;
SELECT a + b * c;
SELECT (a + b) / (c - d);

-- ============================================================================
-- STRING EXPRESSIONS
-- ============================================================================

SELECT 'hello' || ' ' || 'world';
SELECT first_name || ' ' || last_name;

-- ============================================================================
-- COMPARISON EXPRESSIONS
-- ============================================================================

SELECT a = b;
SELECT a <> b;
SELECT a != b;
SELECT a < b;
SELECT a > b;
SELECT a <= b;
SELECT a >= b;

-- ============================================================================
-- LOGICAL EXPRESSIONS
-- ============================================================================

SELECT a AND b;
SELECT a OR b;
SELECT NOT a;
SELECT a AND b OR c;
SELECT a OR b AND c;
SELECT NOT a AND b;
SELECT a AND NOT b;
SELECT (a OR b) AND c;
SELECT a OR (b AND c);

-- ============================================================================
-- IS EXPRESSIONS
-- ============================================================================

SELECT x IS NULL;
SELECT x IS NOT NULL;
SELECT x IS TRUE;
SELECT x IS FALSE;
SELECT x IS UNKNOWN;
SELECT x IS NOT TRUE;
SELECT x IS NOT FALSE;
SELECT x IS NOT UNKNOWN;

-- ============================================================================
-- BETWEEN PREDICATE
-- ============================================================================

SELECT x BETWEEN 1 AND 10;
SELECT x NOT BETWEEN a AND b;
SELECT price BETWEEN 10.00 AND 100.00;

-- ============================================================================
-- IN PREDICATE
-- ============================================================================

SELECT x IN (1, 2, 3);
SELECT name IN ('Alice', 'Bob', 'Charlie');
SELECT x NOT IN (4, 5, 6);
SELECT id IN (SELECT id FROM other_table);
SELECT id NOT IN (SELECT id FROM other_table);

-- ============================================================================
-- LIKE PREDICATE
-- ============================================================================

SELECT name LIKE 'A%';
SELECT name LIKE '%son';
SELECT name LIKE '%mid%';
SELECT name LIKE 'J_n';
SELECT name NOT LIKE 'X%';
SELECT name LIKE '%\%%' ESCAPE '\';

-- ============================================================================
-- SIMILAR TO PREDICATE
-- ============================================================================

SELECT name SIMILAR TO '[A-Z]%';
SELECT name NOT SIMILAR TO '[0-9]+';
SELECT name SIMILAR TO 'a|b|c' ESCAPE '!';

-- ============================================================================
-- EXISTS PREDICATE
-- ============================================================================

SELECT EXISTS (SELECT 1 FROM t);
SELECT NOT EXISTS (SELECT * FROM t WHERE x = 0);

-- ============================================================================
-- QUANTIFIED COMPARISON
-- ============================================================================

SELECT x > ALL (SELECT y FROM t);
SELECT x = ANY (SELECT y FROM t);
SELECT x < SOME (SELECT y FROM t);
SELECT x >= ALL (SELECT y FROM t);

-- ============================================================================
-- CASE EXPRESSIONS
-- ============================================================================

-- Simple CASE
SELECT CASE status
    WHEN 'A' THEN 'Active'
    WHEN 'I' THEN 'Inactive'
    ELSE 'Unknown'
END;

SELECT CASE x
    WHEN 1 THEN 'one'
    WHEN 2 THEN 'two'
    WHEN 3 THEN 'three'
END;

-- Searched CASE
SELECT CASE
    WHEN x < 0 THEN 'negative'
    WHEN x = 0 THEN 'zero'
    WHEN x > 0 THEN 'positive'
END;

SELECT CASE
    WHEN score >= 90 THEN 'A'
    WHEN score >= 80 THEN 'B'
    WHEN score >= 70 THEN 'C'
    WHEN score >= 60 THEN 'D'
    ELSE 'F'
END;

-- ============================================================================
-- CAST EXPRESSIONS
-- ============================================================================

SELECT CAST(x AS INTEGER);
SELECT CAST(y AS VARCHAR(100));
SELECT CAST(z AS DECIMAL(10,2));
SELECT CAST('2024-01-15' AS DATE);
SELECT CAST(amount AS DOUBLE PRECISION);

-- ============================================================================
-- NULLIF AND COALESCE
-- ============================================================================

SELECT NULLIF(a, b);
SELECT NULLIF(x, 0);
SELECT COALESCE(a, b);
SELECT COALESCE(a, b, c, d);
SELECT COALESCE(nullable_col, 'default');

-- ============================================================================
-- AGGREGATE FUNCTIONS
-- ============================================================================

SELECT COUNT(*);
SELECT COUNT(column1);
SELECT COUNT(DISTINCT column1);
SELECT COUNT(ALL column1);
SELECT SUM(amount);
SELECT SUM(DISTINCT amount);
SELECT AVG(price);
SELECT AVG(DISTINCT price);
SELECT MIN(val);
SELECT MAX(val);

-- ============================================================================
-- SCALAR FUNCTIONS
-- ============================================================================

SELECT SUBSTRING(name FROM 1 FOR 3);
SELECT SUBSTRING(name FROM 5);
SELECT UPPER(name);
SELECT LOWER(name);
SELECT TRIM(name);
SELECT TRIM(LEADING ' ' FROM name);
SELECT TRIM(TRAILING ' ' FROM name);
SELECT TRIM(BOTH ' ' FROM name);
SELECT POSITION('x' IN name);
SELECT CHAR_LENGTH(name);
SELECT CHARACTER_LENGTH(name);
SELECT OCTET_LENGTH(data);
SELECT BIT_LENGTH(data);

-- Extract
SELECT EXTRACT(YEAR FROM date_col);
SELECT EXTRACT(MONTH FROM date_col);
SELECT EXTRACT(DAY FROM date_col);
SELECT EXTRACT(HOUR FROM time_col);
SELECT EXTRACT(MINUTE FROM time_col);
SELECT EXTRACT(SECOND FROM time_col);

-- Current datetime
SELECT CURRENT_DATE;
SELECT CURRENT_TIME;
SELECT CURRENT_TIMESTAMP;
SELECT LOCALTIME;
SELECT LOCALTIMESTAMP;

-- User functions
SELECT CURRENT_USER;
SELECT SESSION_USER;
SELECT SYSTEM_USER;
SELECT USER;

-- ============================================================================
-- SUBQUERIES
-- ============================================================================

-- Scalar subquery
SELECT (SELECT MAX(id) FROM t);
SELECT a, (SELECT COUNT(*) FROM t2 WHERE t2.a_id = t1.id);

-- Table subquery / derived table
SELECT * FROM (SELECT a, b FROM t) AS derived;
SELECT * FROM (SELECT * FROM t1 UNION SELECT * FROM t2) AS combined;

-- ============================================================================
-- BASIC SELECT
-- ============================================================================

SELECT *;
SELECT a, b, c;
SELECT DISTINCT a, b;
SELECT ALL a, b;
SELECT t.*;
SELECT t.a, t.b;
SELECT a AS alias1, b alias2;

-- ============================================================================
-- FROM CLAUSE
-- ============================================================================

SELECT * FROM table1;
SELECT * FROM schema1.table1;
SELECT * FROM table1 AS t1;
SELECT * FROM table1 t1;
SELECT * FROM table1, table2;
SELECT * FROM table1, table2, table3;

-- ============================================================================
-- JOIN EXPRESSIONS
-- ============================================================================

-- Cross join
SELECT * FROM t1 CROSS JOIN t2;

-- Inner join
SELECT * FROM t1 INNER JOIN t2 ON t1.id = t2.id;
SELECT * FROM t1 JOIN t2 ON t1.id = t2.id;
SELECT * FROM t1 JOIN t2 USING (id);
SELECT * FROM t1 JOIN t2 USING (a, b, c);

-- Left outer join
SELECT * FROM t1 LEFT JOIN t2 ON t1.id = t2.id;
SELECT * FROM t1 LEFT OUTER JOIN t2 ON t1.id = t2.id;

-- Right outer join
SELECT * FROM t1 RIGHT JOIN t2 ON t1.id = t2.id;
SELECT * FROM t1 RIGHT OUTER JOIN t2 ON t1.id = t2.id;

-- Full outer join
SELECT * FROM t1 FULL JOIN t2 ON t1.id = t2.id;
SELECT * FROM t1 FULL OUTER JOIN t2 ON t1.id = t2.id;

-- Natural joins
SELECT * FROM t1 NATURAL JOIN t2;
SELECT * FROM t1 NATURAL LEFT JOIN t2;
SELECT * FROM t1 NATURAL RIGHT JOIN t2;
SELECT * FROM t1 NATURAL FULL JOIN t2;

-- Multiple joins
SELECT *
FROM t1
    JOIN t2 ON t1.id = t2.t1_id
    JOIN t3 ON t2.id = t3.t2_id
    LEFT JOIN t4 ON t3.id = t4.t3_id;

-- ============================================================================
-- WHERE CLAUSE
-- ============================================================================

SELECT * FROM t WHERE x = 1;
SELECT * FROM t WHERE x > 10 AND y < 20;
SELECT * FROM t WHERE a = 1 OR b = 2;
SELECT * FROM t WHERE NOT deleted;
SELECT * FROM t WHERE status IN ('active', 'pending');
SELECT * FROM t WHERE name LIKE 'A%';
SELECT * FROM t WHERE val BETWEEN 10 AND 100;
SELECT * FROM t WHERE optional_field IS NULL;
SELECT * FROM t WHERE EXISTS (SELECT 1 FROM other WHERE other.id = t.other_id);

-- ============================================================================
-- GROUP BY CLAUSE
-- ============================================================================

SELECT category, COUNT(*) FROM t GROUP BY category;
SELECT a, b, SUM(c) FROM t GROUP BY a, b;
SELECT a, b, SUM(c) FROM t GROUP BY ROLLUP(a, b);
SELECT a, b, SUM(c) FROM t GROUP BY CUBE(a, b);
SELECT a, b, SUM(c) FROM t GROUP BY GROUPING SETS ((a), (b), (a, b));
SELECT a, b, SUM(c) FROM t GROUP BY GROUPING SETS ((a, b), (a), (b), ());

-- ============================================================================
-- HAVING CLAUSE
-- ============================================================================

SELECT category, COUNT(*) FROM t GROUP BY category HAVING COUNT(*) > 5;
SELECT a, SUM(b) FROM t GROUP BY a HAVING SUM(b) > 100;
SELECT dept, AVG(salary) FROM employees GROUP BY dept HAVING AVG(salary) > 50000;

-- ============================================================================
-- ORDER BY CLAUSE
-- ============================================================================

SELECT * FROM t ORDER BY a;
SELECT * FROM t ORDER BY a ASC;
SELECT * FROM t ORDER BY a DESC;
SELECT * FROM t ORDER BY a, b;
SELECT * FROM t ORDER BY a ASC, b DESC;
SELECT * FROM t ORDER BY a NULLS FIRST;
SELECT * FROM t ORDER BY a NULLS LAST;
SELECT * FROM t ORDER BY a ASC NULLS FIRST, b DESC NULLS LAST;

-- ============================================================================
-- SET OPERATIONS
-- ============================================================================

SELECT a FROM t1 UNION SELECT a FROM t2;
SELECT a FROM t1 UNION ALL SELECT a FROM t2;
SELECT a FROM t1 UNION DISTINCT SELECT a FROM t2;
SELECT a FROM t1 INTERSECT SELECT a FROM t2;
SELECT a FROM t1 INTERSECT ALL SELECT a FROM t2;
SELECT a FROM t1 EXCEPT SELECT a FROM t2;
SELECT a FROM t1 EXCEPT ALL SELECT a FROM t2;

-- Multiple set operations
SELECT a FROM t1
UNION
SELECT a FROM t2
UNION
SELECT a FROM t3;

SELECT a FROM t1
UNION ALL
SELECT a FROM t2
INTERSECT
SELECT a FROM t3;

-- ============================================================================
-- COMMON TABLE EXPRESSIONS (WITH CLAUSE)
-- ============================================================================

WITH cte AS (SELECT * FROM t)
SELECT * FROM cte;

WITH
    cte1 AS (SELECT a, b FROM t1),
    cte2 AS (SELECT c, d FROM t2)
SELECT * FROM cte1 JOIN cte2 ON cte1.a = cte2.c;

WITH RECURSIVE ancestors AS (
    SELECT id, parent_id, name FROM employees WHERE id = 1
    UNION ALL
    SELECT e.id, e.parent_id, e.name
    FROM employees e
    JOIN ancestors a ON e.id = a.parent_id
)
SELECT * FROM ancestors;

-- ============================================================================
-- INSERT STATEMENTS
-- ============================================================================

INSERT INTO t VALUES (1, 2, 3);
INSERT INTO t VALUES (1, 'text', 3.14);
INSERT INTO t (a, b, c) VALUES (1, 2, 3);
INSERT INTO t (col1, col2) VALUES (1, 2), (3, 4), (5, 6);
INSERT INTO t DEFAULT VALUES;
INSERT INTO t SELECT * FROM other_table;
INSERT INTO t (a, b) SELECT x, y FROM other_table WHERE z > 0;

-- ============================================================================
-- UPDATE STATEMENTS
-- ============================================================================

UPDATE t SET a = 1;
UPDATE t SET a = 1, b = 2;
UPDATE t SET a = b + 1;
UPDATE t SET a = 1 WHERE id = 5;
UPDATE t SET status = 'inactive' WHERE last_login < DATE '2024-01-01';
UPDATE t SET a = (SELECT MAX(x) FROM other);

-- ============================================================================
-- DELETE STATEMENTS
-- ============================================================================

DELETE FROM t;
DELETE FROM t WHERE id = 1;
DELETE FROM t WHERE status = 'obsolete';
DELETE FROM t WHERE id IN (SELECT id FROM obsolete_items);
DELETE FROM t WHERE NOT active AND created < DATE '2020-01-01';

-- ============================================================================
-- CREATE TABLE
-- ============================================================================

CREATE TABLE simple_table (
    id INTEGER,
    name VARCHAR(100)
);

CREATE TABLE with_constraints (
    id INTEGER PRIMARY KEY,
    email VARCHAR(255) UNIQUE NOT NULL,
    age INTEGER CHECK (age >= 0),
    dept_id INTEGER REFERENCES departments(id)
);

CREATE TABLE with_defaults (
    id INTEGER PRIMARY KEY,
    created TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    status VARCHAR(20) DEFAULT 'pending',
    counter INTEGER DEFAULT 0
);

CREATE TABLE all_types (
    c1 CHAR(10),
    c2 VARCHAR(100),
    c3 CLOB,
    c4 NCHAR(10),
    c5 NVARCHAR(100),
    c6 NCLOB,
    n1 SMALLINT,
    n2 INTEGER,
    n3 INT,
    n4 BIGINT,
    n5 NUMERIC(10),
    n6 NUMERIC(10,2),
    n7 DECIMAL(10),
    n8 DECIMAL(10,2),
    n9 DEC(10,2),
    n10 FLOAT,
    n11 FLOAT(24),
    n12 REAL,
    n13 DOUBLE PRECISION,
    b1 BOOLEAN,
    d1 DATE,
    d2 TIME,
    d3 TIME WITH TIME ZONE,
    d4 TIMESTAMP,
    d5 TIMESTAMP WITH TIME ZONE,
    i1 INTERVAL YEAR,
    i2 INTERVAL YEAR TO MONTH,
    i3 INTERVAL DAY TO SECOND,
    x1 BLOB
);

CREATE TABLE with_table_constraints (
    a INTEGER,
    b INTEGER,
    c INTEGER,
    PRIMARY KEY (a),
    UNIQUE (b, c),
    CHECK (a > 0),
    FOREIGN KEY (b) REFERENCES other(id)
);

CREATE TABLE with_foreign_key_actions (
    id INTEGER PRIMARY KEY,
    parent_id INTEGER REFERENCES parents(id)
        ON DELETE CASCADE
        ON UPDATE SET NULL
);

CREATE TEMPORARY TABLE temp_data (
    id INTEGER,
    val VARCHAR(100)
);

CREATE GLOBAL TEMPORARY TABLE global_temp (
    id INTEGER,
    data VARCHAR(100)
) ON COMMIT PRESERVE ROWS;

CREATE LOCAL TEMPORARY TABLE local_temp (
    id INTEGER,
    data VARCHAR(100)
) ON COMMIT DELETE ROWS;

-- ============================================================================
-- DROP TABLE
-- ============================================================================

DROP TABLE t;
DROP TABLE IF EXISTS t;
DROP TABLE t CASCADE;
DROP TABLE t RESTRICT;

-- ============================================================================
-- CREATE VIEW
-- ============================================================================

CREATE VIEW simple_view AS
SELECT id, name FROM employees;

CREATE VIEW filtered_view AS
SELECT * FROM orders WHERE status = 'pending';

CREATE VIEW joined_view AS
SELECT e.name, d.name AS dept
FROM employees e
JOIN departments d ON e.dept_id = d.id;

CREATE VIEW view_with_check AS
SELECT * FROM products WHERE active = TRUE
WITH CHECK OPTION;

CREATE VIEW view_with_local_check AS
SELECT * FROM orders WHERE amount > 0
WITH LOCAL CHECK OPTION;

CREATE VIEW view_with_cascaded_check AS
SELECT * FROM invoices WHERE paid = FALSE
WITH CASCADED CHECK OPTION;

-- ============================================================================
-- DROP VIEW
-- ============================================================================

DROP VIEW v;
DROP VIEW IF EXISTS v;
DROP VIEW v CASCADE;
DROP VIEW v RESTRICT;

-- ============================================================================
-- TRANSACTION STATEMENTS
-- ============================================================================

COMMIT;
COMMIT WORK;
ROLLBACK;
ROLLBACK WORK;
SAVEPOINT sp1;
RELEASE SAVEPOINT sp1;
ROLLBACK TO SAVEPOINT sp1;

-- ============================================================================
-- COMPLEX QUERIES
-- ============================================================================

-- Complex query with multiple features
WITH regional_sales AS (
    SELECT region, SUM(amount) AS total_sales
    FROM orders
    GROUP BY region
),
top_regions AS (
    SELECT region
    FROM regional_sales
    WHERE total_sales > (SELECT AVG(total_sales) FROM regional_sales)
)
SELECT region, product, SUM(quantity) AS units, SUM(amount) AS total
FROM orders
WHERE region IN (SELECT region FROM top_regions)
GROUP BY region, product
HAVING SUM(amount) > 1000
ORDER BY region, total DESC;

-- Query with multiple joins and subqueries
SELECT
    c.name AS customer_name,
    COUNT(o.id) AS order_count,
    SUM(o.total) AS total_spent,
    (SELECT MAX(order_date) FROM orders WHERE customer_id = c.id) AS last_order
FROM customers c
LEFT JOIN orders o ON c.id = o.customer_id
LEFT JOIN order_items oi ON o.id = oi.order_id
WHERE c.status = 'active'
    AND o.order_date >= DATE '2024-01-01'
GROUP BY c.id, c.name
HAVING COUNT(o.id) > 0
ORDER BY total_spent DESC NULLS LAST;

-- Query with CASE and aggregates
SELECT
    product_category,
    COUNT(*) AS total_products,
    SUM(CASE WHEN stock > 0 THEN 1 ELSE 0 END) AS in_stock,
    SUM(CASE WHEN stock = 0 THEN 1 ELSE 0 END) AS out_of_stock,
    AVG(price) AS avg_price,
    CASE
        WHEN AVG(price) < 10 THEN 'budget'
        WHEN AVG(price) < 50 THEN 'mid-range'
        ELSE 'premium'
    END AS price_tier
FROM products
GROUP BY product_category
ORDER BY total_products DESC;

-- Recursive CTE for hierarchical data
WITH RECURSIVE category_tree AS (
    SELECT id, name, parent_id, 1 AS level, CAST(name AS VARCHAR(1000)) AS path
    FROM categories
    WHERE parent_id IS NULL
    UNION ALL
    SELECT c.id, c.name, c.parent_id, ct.level + 1, ct.path || ' > ' || c.name
    FROM categories c
    JOIN category_tree ct ON c.parent_id = ct.id
)
SELECT id, name, level, path
FROM category_tree
ORDER BY path;

-- ========================================
-- ALTER TABLE
-- ========================================

-- Add column
ALTER TABLE employees ADD COLUMN hire_date DATE;
ALTER TABLE employees ADD COLUMN bonus DECIMAL(10,2);

-- Drop column
ALTER TABLE employees DROP COLUMN temp_field;
ALTER TABLE employees DROP COLUMN old_data CASCADE;
ALTER TABLE employees DROP COLUMN unused_col RESTRICT;

-- Alter column
ALTER TABLE employees ALTER COLUMN salary SET DEFAULT 50000;
ALTER TABLE employees ALTER COLUMN salary DROP DEFAULT;
ALTER TABLE employees ALTER COLUMN name SET NOT NULL;
ALTER TABLE employees ALTER COLUMN notes DROP NOT NULL;

-- Rename
ALTER TABLE employees RENAME COLUMN emp_id TO employee_id;
ALTER TABLE employees RENAME TO staff;

-- Add constraints
ALTER TABLE employees ADD CONSTRAINT pk_emp PRIMARY KEY (employee_id);
ALTER TABLE employees ADD CONSTRAINT uq_email UNIQUE (email);
ALTER TABLE employees ADD CHECK (salary > 0);

-- Drop constraints
ALTER TABLE employees DROP CONSTRAINT fk_dept;
ALTER TABLE employees DROP CONSTRAINT uq_email CASCADE;

-- Multiple actions
ALTER TABLE employees
    ADD COLUMN created_at TIMESTAMP,
    ADD COLUMN updated_at TIMESTAMP,
    DROP COLUMN legacy_field;

-- ========================================
-- SCHEMA
-- ========================================

CREATE SCHEMA hr;
CREATE SCHEMA hr AUTHORIZATION admin;
CREATE SCHEMA AUTHORIZATION admin;

DROP SCHEMA hr;
DROP SCHEMA hr CASCADE;
DROP SCHEMA hr RESTRICT;

-- ========================================
-- DOMAIN
-- ========================================

-- Basic domain
CREATE DOMAIN positive_int AS INTEGER;
CREATE DOMAIN email_addr AS VARCHAR(255);

-- Domain with default
CREATE DOMAIN salary_type AS DECIMAL(10,2) DEFAULT 0.00;

-- Domain with check constraint
CREATE DOMAIN positive_int AS INTEGER CHECK (VALUE > 0);
CREATE DOMAIN percentage AS DECIMAL(5,2) CHECK (VALUE >= 0 AND VALUE <= 100);

-- Domain with default and check
CREATE DOMAIN rating AS INTEGER DEFAULT 5 CHECK (VALUE >= 1 AND VALUE <= 10);

-- Alter domain
ALTER DOMAIN positive_int SET DEFAULT 1;
ALTER DOMAIN positive_int DROP DEFAULT;
ALTER DOMAIN positive_int ADD CHECK (VALUE < 1000000);
ALTER DOMAIN positive_int DROP CONSTRAINT chk_max;

-- Drop domain
DROP DOMAIN positive_int;
DROP DOMAIN positive_int CASCADE;
DROP DOMAIN positive_int RESTRICT;

-- ========================================
-- CURSOR OPERATIONS
-- ========================================

-- Basic cursor declaration
DECLARE emp_cursor CURSOR FOR SELECT * FROM employees;
DECLARE dept_cursor CURSOR FOR SELECT id, name FROM departments WHERE active = 1;

-- Scroll cursor
DECLARE scroll_cur SCROLL CURSOR FOR SELECT id FROM items;

-- Insensitive cursor
DECLARE insens_cur INSENSITIVE CURSOR FOR SELECT name FROM users;

-- Insensitive scroll cursor
DECLARE insens_scroll_cur INSENSITIVE SCROLL CURSOR FOR SELECT * FROM products;

-- Cursor with hold
DECLARE hold_cur CURSOR WITH HOLD FOR SELECT name FROM users;
DECLARE scroll_hold_cur SCROLL CURSOR WITH HOLD FOR SELECT id FROM items;
DECLARE insens_hold_cur INSENSITIVE CURSOR WITH HOLD FOR SELECT name FROM users;
DECLARE full_cur INSENSITIVE SCROLL CURSOR WITH HOLD FOR SELECT * FROM data;

-- Open cursor
OPEN emp_cursor;
OPEN dept_cursor;

-- Fetch - basic forms
FETCH emp_cursor INTO emp_id, emp_name;
FETCH FROM dept_cursor INTO dept_id, dept_name;

-- Fetch with orientation
FETCH NEXT FROM emp_cursor INTO emp_id, emp_name;
FETCH PRIOR FROM scroll_cur INTO item_id;
FETCH FIRST FROM scroll_cur INTO first_id;
FETCH LAST FROM scroll_cur INTO last_id;

-- Fetch with position
FETCH ABSOLUTE 5 FROM scroll_cur INTO item_id;
FETCH ABSOLUTE 1 FROM scroll_cur INTO first_item;
FETCH RELATIVE 1 FROM scroll_cur INTO next_id;
FETCH RELATIVE -1 FROM scroll_cur INTO prev_id;

-- Close cursor
CLOSE emp_cursor;
CLOSE dept_cursor;
CLOSE scroll_cur;

-- ========================================
-- GRANT/REVOKE STATEMENTS
-- ========================================

-- Basic GRANT on table
GRANT SELECT ON employees TO hr_user;
GRANT INSERT ON employees TO hr_user;
GRANT UPDATE ON employees TO hr_user;
GRANT DELETE ON employees TO admin;
GRANT REFERENCES ON employees TO app_user;

-- Multiple privileges
GRANT SELECT, INSERT ON employees TO app_user;
GRANT SELECT, INSERT, UPDATE, DELETE ON payroll TO admin;

-- All privileges
GRANT ALL ON employees TO superuser;
GRANT ALL PRIVILEGES ON employees TO dba;

-- Column-specific privileges
GRANT SELECT (name, salary) ON employees TO analyst;
GRANT UPDATE (salary, bonus) ON employees TO manager;
GRANT INSERT (name, department) ON employees TO hr_user;
GRANT REFERENCES (id) ON employees TO foreign_app;

-- GRANT to multiple grantees
GRANT SELECT ON employees TO user1, user2, user3;
GRANT SELECT, INSERT ON employees TO hr_user, hr_admin;

-- GRANT to PUBLIC
GRANT SELECT ON public_info TO PUBLIC;

-- GRANT WITH GRANT OPTION
GRANT SELECT ON employees TO admin WITH GRANT OPTION;
GRANT SELECT, UPDATE ON employees TO manager WITH GRANT OPTION;
GRANT ALL ON employees TO dba WITH GRANT OPTION;

-- GRANT on specific object types
GRANT SELECT ON TABLE employees TO analyst;
GRANT USAGE ON DOMAIN positive_int TO app_user;
GRANT EXECUTE ON FUNCTION calc_bonus TO hr_user;
GRANT EXECUTE ON PROCEDURE update_salary TO hr_admin;
GRANT USAGE ON SCHEMA hr TO hr_user;

-- REVOKE statements
REVOKE SELECT ON employees FROM temp_user;
REVOKE INSERT, UPDATE ON employees FROM contractor;
REVOKE ALL ON payroll FROM former_employee;

-- REVOKE with CASCADE/RESTRICT
REVOKE SELECT ON employees FROM user1 CASCADE;
REVOKE UPDATE ON employees FROM user2 RESTRICT;

-- REVOKE GRANT OPTION FOR
REVOKE GRANT OPTION FOR SELECT ON employees FROM manager;
REVOKE GRANT OPTION FOR ALL ON employees FROM admin;

-- REVOKE on object types
REVOKE SELECT ON TABLE employees FROM temp_user;
REVOKE EXECUTE ON FUNCTION calc_bonus FROM contractor;

-- ========================================
-- ROLE MANAGEMENT
-- ========================================

-- Create roles
CREATE ROLE hr_admin;
CREATE ROLE readonly_user;
CREATE ROLE app_service;

-- Create role with admin option
CREATE ROLE superadmin WITH ADMIN OPTION;

-- Drop roles
DROP ROLE temp_role;
DROP ROLE old_admin;

-- ========================================
-- TRIGGERS
-- ========================================

-- Basic AFTER trigger
CREATE TRIGGER audit_insert
AFTER INSERT ON employees
FOR EACH ROW
INSERT INTO audit_log (tbl_name, action_type, created_at) VALUES ('employees', 'INSERT', CURRENT_TIMESTAMP);

-- BEFORE trigger
CREATE TRIGGER validate_salary
BEFORE UPDATE ON employees
FOR EACH ROW
UPDATE employees SET modified_date = CURRENT_TIMESTAMP WHERE id = 1;

-- INSTEAD OF trigger (for views)
CREATE TRIGGER view_insert
INSTEAD OF INSERT ON employee_view
FOR EACH ROW
INSERT INTO employees (name, dept) VALUES ('test', 'HR');

-- Trigger with WHEN clause
CREATE TRIGGER salary_check
AFTER UPDATE ON employees
FOR EACH ROW
WHEN (1 = 1)
INSERT INTO salary_changes VALUES (1, 50000, 60000);

-- Trigger with REFERENCING clause
CREATE TRIGGER track_changes
AFTER UPDATE ON employees
REFERENCING OLD ROW AS old_emp NEW ROW AS new_emp
FOR EACH ROW
INSERT INTO changes_log VALUES (1);

-- Statement-level trigger
CREATE TRIGGER daily_summary
AFTER DELETE ON employees
FOR EACH STATEMENT
INSERT INTO event_log (event_type) VALUES ('BULK_DELETE');

-- UPDATE OF specific columns
CREATE TRIGGER salary_update
AFTER UPDATE OF salary ON employees
FOR EACH ROW
INSERT INTO salary_audit VALUES (1, 50000);

-- Trigger with compound statement
CREATE TRIGGER complex_trigger
AFTER INSERT ON employees
FOR EACH ROW
BEGIN ATOMIC
  INSERT INTO log1 VALUES (1);
  INSERT INTO log2 VALUES (2)
END;

-- Drop trigger
DROP TRIGGER audit_insert;
DROP TRIGGER old_trigger;

-- ========================================
-- PROCEDURES AND FUNCTIONS
-- ========================================

-- Simple procedure with no parameters
CREATE PROCEDURE do_nothing()
SELECT 1;

-- Procedure with IN parameters
CREATE PROCEDURE update_salary(IN emp_id INTEGER, IN new_salary DECIMAL(10,2))
UPDATE employees SET salary = new_salary WHERE id = emp_id;

-- Procedure with OUT parameter
CREATE PROCEDURE get_count(OUT total INTEGER)
SELECT COUNT(*) FROM employees;

-- Procedure with INOUT parameter
CREATE PROCEDURE increment_value(INOUT val INTEGER)
SELECT val + 1;

-- Procedure with multiple characteristics
CREATE PROCEDURE complex_proc(IN x INTEGER)
LANGUAGE SQL
DETERMINISTIC
CONTAINS SQL
SQL SECURITY DEFINER
SELECT x;

-- Procedure with compound body
CREATE PROCEDURE multi_step(IN id INTEGER)
BEGIN
  UPDATE employees SET status = 1 WHERE emp_id = id;
  INSERT INTO audit_log (action_name) VALUES ('updated')
END;

-- Procedure with BEGIN ATOMIC
CREATE PROCEDURE atomic_proc(IN x INTEGER)
BEGIN ATOMIC
  INSERT INTO t1 VALUES (x);
  INSERT INTO t2 VALUES (x)
END;

-- Simple function returning value
CREATE FUNCTION double_it(x INTEGER) RETURNS INTEGER
RETURN x * 2;

-- Function with DECIMAL return type
CREATE FUNCTION calc_tax(amount DECIMAL(10,2)) RETURNS DECIMAL(10,2)
DETERMINISTIC
RETURN amount * 0.25;

-- Function with multiple parameters
CREATE FUNCTION add_numbers(a INTEGER, b INTEGER) RETURNS INTEGER
RETURN a + b;

-- Function with characteristics
CREATE FUNCTION get_status(emp_id INTEGER) RETURNS VARCHAR(20)
LANGUAGE SQL
NOT DETERMINISTIC
READS SQL DATA
SQL SECURITY INVOKER
SELECT status FROM employees WHERE id = emp_id;

-- Function with compound body
CREATE FUNCTION complex_calc(x INTEGER) RETURNS INTEGER
BEGIN
  RETURN x * x + 1
END;

-- CALL statements
CALL do_nothing();
CALL update_salary(123, 75000.00);
CALL increment_value(42);
CALL schema_name.proc_name(1, 2, 3);

-- RETURN statements (standalone)
RETURN 42;
RETURN x + y;
RETURN;

-- DROP statements
DROP PROCEDURE do_nothing;
DROP PROCEDURE old_proc CASCADE;
DROP PROCEDURE temp_proc RESTRICT;
DROP FUNCTION double_it;
DROP FUNCTION calc_tax CASCADE;
DROP FUNCTION old_func RESTRICT;

-- ========================================
-- CONTROL FLOW STATEMENTS
-- ========================================

-- Simple IF statement
IF x > 0 THEN
  SELECT 1
END IF;

-- IF with ELSE
IF x > 0 THEN
  SELECT 1
ELSE
  SELECT 0
END IF;

-- IF with ELSEIF
IF x > 10 THEN
  SELECT 'large'
ELSEIF x > 5 THEN
  SELECT 'medium'
ELSEIF x > 0 THEN
  SELECT 'small'
ELSE
  SELECT 'zero or negative'
END IF;

-- WHILE loop
WHILE i < 10 DO
  SELECT i
END WHILE;

-- Labeled WHILE loop
myloop: WHILE i < 10 DO
  SELECT i
END WHILE myloop;

-- Simple LOOP
LOOP
  SELECT 1
END LOOP;

-- Labeled LOOP
infinite: LOOP
  SELECT 1
END LOOP infinite;

-- REPEAT loop
REPEAT
  SELECT i
UNTIL i > 10
END REPEAT;

-- Labeled REPEAT
countdown: REPEAT
  SELECT i
UNTIL i = 0
END REPEAT countdown;

-- LEAVE statement
LEAVE myloop;
LEAVE outer_loop;

-- ITERATE statement
ITERATE myloop;
ITERATE inner_loop;

-- Exception handlers
DECLARE CONTINUE HANDLER FOR SQLEXCEPTION SELECT 'error';
DECLARE EXIT HANDLER FOR SQLWARNING SELECT 'warning';
DECLARE UNDO HANDLER FOR NOT FOUND SELECT 'not found';
DECLARE CONTINUE HANDLER FOR SQLSTATE '45000' SELECT 'custom error';
DECLARE EXIT HANDLER FOR my_condition SELECT 'custom condition';

-- Multiple conditions in handler
DECLARE CONTINUE HANDLER FOR SQLEXCEPTION, SQLWARNING SELECT 'any problem';

-- SIGNAL statements
SIGNAL SQLSTATE '45000';
SIGNAL my_error_condition;

-- RESIGNAL statements
RESIGNAL;
RESIGNAL SQLSTATE '45001';
RESIGNAL my_other_condition;

-- ========================================
-- Phase 7: Window Functions
-- ========================================

-- Basic window functions
SELECT name, salary, ROW_NUMBER() OVER (ORDER BY salary DESC) AS rn FROM employees;
SELECT name, RANK() OVER (ORDER BY hire_date) AS hire_rn FROM employees;
SELECT name, DENSE_RANK() OVER (ORDER BY salary DESC) AS dense_rn FROM employees;
SELECT name, PERCENT_RANK() OVER (ORDER BY salary) AS pct_rn FROM employees;
SELECT name, CUME_DIST() OVER (ORDER BY salary) AS cumulative_dist FROM employees;
SELECT name, NTILE(4) OVER (ORDER BY salary) AS quartile FROM employees;

-- LEAD and LAG
SELECT name, salary, LAG(salary) OVER (ORDER BY hire_date) AS prev_salary FROM employees;
SELECT name, salary, LEAD(salary) OVER (ORDER BY hire_date) AS next_salary FROM employees;
SELECT name, salary, LAG(salary, 2) OVER (ORDER BY hire_date) AS prev2_salary FROM employees;
SELECT name, salary, LEAD(salary, 1, 0) OVER (ORDER BY hire_date) AS next_salary_default FROM employees;

-- FIRST_VALUE, LAST_VALUE, NTH_VALUE
SELECT name, salary, FIRST_VALUE(name) OVER (ORDER BY salary DESC) AS highest_paid FROM employees;
SELECT name, salary, LAST_VALUE(name) OVER (ORDER BY salary DESC) AS curr_lowest FROM employees;
SELECT name, salary, NTH_VALUE(name, 3) OVER (ORDER BY salary DESC) AS third_highest FROM employees;

-- Window with PARTITION BY
SELECT dept, name, salary, ROW_NUMBER() OVER (PARTITION BY dept ORDER BY salary DESC) AS dept_rn FROM employees;
SELECT dept, name, AVG(salary) OVER (PARTITION BY dept) AS dept_avg FROM employees;
SELECT dept, name, SUM(salary) OVER (PARTITION BY dept ORDER BY hire_date) AS running_total FROM employees;

-- Frame specifications
SELECT name, salary, AVG(salary) OVER (ORDER BY hire_date ROWS UNBOUNDED PRECEDING) AS running_avg FROM employees;
SELECT name, salary, SUM(salary) OVER (ORDER BY hire_date ROWS BETWEEN UNBOUNDED PRECEDING AND CURRENT ROW) AS running_sum FROM employees;
SELECT name, salary, AVG(salary) OVER (ORDER BY hire_date ROWS BETWEEN 1 PRECEDING AND 1 FOLLOWING) AS moving_avg FROM employees;
SELECT name, salary, COUNT(*) OVER (ORDER BY hire_date RANGE UNBOUNDED PRECEDING) AS count_so_far FROM employees;

-- Frame with GROUPS
SELECT name, salary, SUM(salary) OVER (ORDER BY dept GROUPS BETWEEN 1 PRECEDING AND 1 FOLLOWING) AS group_sum FROM employees;

-- Frame exclusions
SELECT name, salary, AVG(salary) OVER (ORDER BY salary ROWS BETWEEN 1 PRECEDING AND 1 FOLLOWING EXCLUDE CURRENT ROW) AS avg_neighbors FROM employees;
SELECT name, salary, SUM(salary) OVER (ORDER BY salary ROWS BETWEEN UNBOUNDED PRECEDING AND CURRENT ROW EXCLUDE TIES) AS sum_excl_ties FROM employees;
SELECT name, salary, COUNT(*) OVER (ORDER BY salary ROWS BETWEEN UNBOUNDED PRECEDING AND UNBOUNDED FOLLOWING EXCLUDE GROUP) AS count_excl_group FROM employees;

-- Aggregate with OVER
SELECT name, salary, SUM(salary) OVER () AS total_salary FROM employees;
SELECT name, salary, AVG(salary) OVER (PARTITION BY dept) AS dept_avg FROM employees;
SELECT name, salary, MAX(salary) OVER (ORDER BY hire_date ROWS BETWEEN UNBOUNDED PRECEDING AND CURRENT ROW) AS max_so_far FROM employees;

-- FILTER clause (not yet implemented - aggregate OVER form needs work)
-- SELECT dept, COUNT(*) FILTER (WHERE salary > 50000) OVER (PARTITION BY dept) AS high_earners FROM employees;

-- Named windows (WINDOW clause in SELECT - not yet implemented)
-- SELECT name, salary,
--        SUM(salary) OVER w AS running_sum,
--        AVG(salary) OVER w AS running_avg
-- FROM employees
-- WINDOW w AS (PARTITION BY dept ORDER BY hire_date);

-- Window reference by name
SELECT name, ROW_NUMBER() OVER mywin AS rn FROM employees;

-- ===== Session Statements (SQL:1999) =====

-- SET SCHEMA
SET SCHEMA 'public';

-- SET CATALOG
SET CATALOG 'main_catalog';

-- SET ROLE
SET ROLE admin_role;
SET ROLE NONE;

-- SET TIME ZONE
SET TIME ZONE LOCAL;

-- SET NAMES
SET NAMES 'UTF8';

-- SET PATH
SET PATH 'schema1';

-- SET SESSION AUTHORIZATION
SET SESSION AUTHORIZATION 'app_user';

-- SET CONSTRAINTS
SET CONSTRAINTS ALL DEFERRED;
SET CONSTRAINTS fk_order IMMEDIATE;
SET CONSTRAINTS fk_order, fk_customer DEFERRED;

-- ===== PSM FOR Loop (SQL:1999) =====

-- Simple FOR loop
FOR ord AS SELECT order_id FROM orders DO
    CALL process_order(ord.order_id)
END FOR;

-- FOR loop inside procedure
CREATE PROCEDURE process_all_orders()
BEGIN
    FOR ord AS SELECT order_id, customer_id FROM orders WHERE status = 1 DO
        CALL process_order(ord.order_id);
        UPDATE orders SET status = 2 WHERE order_id = ord.order_id
    END FOR
END;

-- ===== PSM CASE Statement (SQL:1999) =====

-- Simple CASE statement
CREATE PROCEDURE handle_status(IN status VARCHAR(20))
BEGIN
    CASE status
        WHEN 'active' THEN
            CALL log_active()
        WHEN 'pending' THEN
            CALL log_pending()
        ELSE
            CALL log_default()
    END CASE
END;

-- Searched CASE statement
CREATE PROCEDURE handle_amount(IN amount INTEGER)
BEGIN
    CASE
        WHEN amount > 100 THEN
            CALL process_large(amount)
        WHEN amount > 0 THEN
            CALL process_small(amount)
        ELSE
            CALL process_zero()
    END CASE
END;

-- End of megatest
