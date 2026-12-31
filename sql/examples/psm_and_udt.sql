-- psm_and_udt.sql - SQL:1999 object-relational types and SQL/PSM routines
--
-- Demonstrates ISO/IEC 9075-2 and 9075-4 (SQL/PSM) features:
--   - Structured user-defined types with single inheritance (UNDER)
--   - Typed columns, NEW constructors, method calls, and DEREF / ->
--   - Stored procedures and functions with DECLARE, SET, IF, WHILE, handlers
--   - Triggers with REFERENCING, WHEN, and BEGIN ATOMIC blocks
--   - Transactions with savepoints and isolation levels

CREATE TYPE address_t AS (
    street  VARCHAR(100),
    city    VARCHAR(60),
    postal  VARCHAR(20)
) NOT FINAL;

CREATE TYPE intl_address_t UNDER address_t AS (
    country CHAR(2)
) FINAL;

CREATE TABLE accounts (
    account_id  INTEGER PRIMARY KEY,
    owner_name  VARCHAR(80) NOT NULL,
    balance     DECIMAL(14, 2) NOT NULL DEFAULT 0,
    mailing     address_t,
    updated_at  TIMESTAMP(3) WITH TIME ZONE
);

CREATE TABLE ledger (
    entry_id    INTEGER PRIMARY KEY,
    account_id  INTEGER NOT NULL REFERENCES accounts (account_id),
    delta       DECIMAL(14, 2) NOT NULL,
    recorded_at TIMESTAMP WITH TIME ZONE NOT NULL
);

-- Function using SQL/PSM local variables, IF/ELSEIF, and RETURN
CREATE FUNCTION compute_fee(
    IN amount DECIMAL(14, 2),
    IN is_vip BOOLEAN
) RETURNS DECIMAL(14, 2)
LANGUAGE SQL
DETERMINISTIC
CONTAINS SQL
BEGIN
    DECLARE rate DECIMAL(6, 4) DEFAULT 0.0250;
    DECLARE fee DECIMAL(14, 2);

    IF is_vip IS TRUE THEN
        SET rate = 0.0050;
    ELSEIF amount >= 10000 THEN
        SET rate = 0.0150;
    END IF;

    SET fee = amount * rate;
    RETURN fee;
END;

-- Procedure transferring funds with condition handler and loop
CREATE PROCEDURE apply_batches(IN target_id INTEGER, IN batch_count INTEGER)
LANGUAGE SQL
MODIFIES SQL DATA
BEGIN
    DECLARE i INTEGER DEFAULT 0;
    DECLARE CONTINUE HANDLER FOR SQLSTATE '02000'
        SET i = batch_count;

    batch_loop: WHILE i < batch_count DO
        UPDATE accounts a
        SET balance = balance + 10.00,
            updated_at = CURRENT_TIMESTAMP
        WHERE a.account_id = target_id;
        SET i = i + 1;
    END WHILE batch_loop;
END;

-- Trigger recording balance mutations in an atomic compound block
CREATE TRIGGER log_balance_change
AFTER UPDATE OF balance ON accounts
REFERENCING OLD ROW AS prev_row NEW ROW AS next_row
FOR EACH ROW
WHEN (next_row.balance <> prev_row.balance)
BEGIN ATOMIC
    INSERT INTO ledger (entry_id, account_id, delta, recorded_at)
    VALUES (1, next_row.account_id, next_row.balance - prev_row.balance,
            CURRENT_TIMESTAMP);
END;

-- Object-relational query: method calls, TREAT, SPECIFICTYPE, AT TIME ZONE
SELECT
    a.account_id,
    a.mailing.format_label(),
    a.mailing.SPECIFICTYPE,
    a.updated_at AT TIME ZONE 'UTC' AS utc_updated
FROM accounts AS a
WHERE a.mailing IS OF (intl_address_t)
  AND a.updated_at AT TIME ZONE 'UTC' >= TIMESTAMP '2025-01-01 00:00:00';

-- Transaction with savepoint and rollback
START TRANSACTION ISOLATION LEVEL SERIALIZABLE, READ WRITE;
SAVEPOINT before_transfer;
CALL apply_batches(42, 3);
RELEASE SAVEPOINT before_transfer;
COMMIT WORK;
