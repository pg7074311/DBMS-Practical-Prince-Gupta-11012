-- ============================================================
-- Name           : <YourName>
-- Roll Number    : <RollNo>
-- Unit Number    : 4
-- Question Number: 4.3
-- Practical Title: Transaction Schedule & Concurrency Control Simulator
-- Platform       : MySQL 8.0 (MySQL Workbench)
-- ============================================================

DROP DATABASE IF EXISTS bank;
CREATE DATABASE bank;
USE bank;
SET SQL_SAFE_UPDATES = 0;

-- Helper: runs a statement that is EXPECTED to fail and shows the error message
-- instead of stopping the script (MySQL Workbench halts at the first error).
DROP PROCEDURE IF EXISTS try_run;
DELIMITER $$
CREATE PROCEDURE try_run(IN p_sql TEXT)
BEGIN
    DECLARE v_failed INT DEFAULT 0;
    DECLARE CONTINUE HANDLER FOR SQLEXCEPTION
    BEGIN
        GET DIAGNOSTICS CONDITION 1 @e_no = MYSQL_ERRNO, @e_msg = MESSAGE_TEXT;
        SET v_failed = 1;
        SELECT CONCAT('REJECTED (error ', @e_no, '): ', @e_msg) AS result, p_sql AS statement;
    END;
    SET @stmt = p_sql;
    PREPARE s FROM @stmt;
    EXECUTE s;
    DEALLOCATE PREPARE s;
    IF v_failed = 0 THEN SELECT 'Statement succeeded' AS result, p_sql AS statement; END IF;
END$$
DELIMITER ;

CREATE TABLE Account (
    acc_no  INT PRIMARY KEY,
    holder  VARCHAR(50) NOT NULL,
    balance DECIMAL(12,2) NOT NULL CHECK (balance >= 0)
) ENGINE=InnoDB;                       -- InnoDB is required for transactions & row locks
INSERT INTO Account VALUES (1,'Asha',1000),(2,'Rohan',500);

/* ------------------------------------------------------------
   PART A: LOST UPDATE SCHEDULE (A = account 1, initial A = 1000)
   T1: deposit 200          T2: withdraw 100
   Time | T1               | T2
    1   | R1(A)  -> 1000   |
    2   |                  | R2(A) -> 1000
    3   | W1(A)  = 1200    |
    4   |                  | W2(A)  = 900      <- overwrites T1's write
    5   | Commit           | Commit
   Final A = 900. Correct serial result = 1100. T1's deposit is LOST.

   DIRTY READ example: T1 writes A=1200 (uncommitted), T2 reads 1200, T1 ROLLBACKs.
   T2 acted on a value that never existed.

   PART B: PRECEDENCE GRAPH (conflict serializability)
   Conflicting pairs on A:
     R1(A) before W2(A)  -> edge T1 -> T2
     R2(A) before W1(A)  -> edge T2 -> T1
     W1(A) before W2(A)  -> edge T1 -> T2
   Graph: T1 <-> T2 contains a CYCLE  => schedule NOT conflict serializable.

   PART C: CORRECTED SCHEDULE (serial T1 then T2, or via locking)
    1 | Lock-X1(A) R1(A)=1000 W1(A)=1200 Commit Unlock(A)
    2 |                       Lock-X2(A) R2(A)=1200 W2(A)=1100 Commit Unlock(A)
   Final A = 1100. Precedence graph: only T1 -> T2, acyclic => serializable.

   PART D: THEORY
   ACID: Atomicity (all-or-nothing, via undo log) | Consistency (constraints hold
         before/after) | Isolation (concurrent = some serial order) | Durability
         (committed data survives crash, via redo log).
   Recoverable schedule: a transaction commits only after every transaction whose
         data it read has committed.
   Cascadeless schedule: transactions read only COMMITTED data, so no cascading
         rollbacks (dirty reads prohibited).
   Strict 2PL: hold exclusive locks until commit/abort -> prevents lost update and
         dirty read; the precedence graph is always acyclic.
   Timestamp ordering: each item keeps read_TS/write_TS; an operation arriving
         "too late" (e.g. T2 older than the last writer) aborts and restarts, so
         execution is equivalent to timestamp order.
   ------------------------------------------------------------ */

-- PART E: SQL demonstrations -------------------------------------------------

-- E1: Atomic transfer with COMMIT
SELECT '--- E1: transfer 300 from Asha to Rohan, COMMIT ---' AS info;
START TRANSACTION;
UPDATE Account SET balance = balance - 300 WHERE acc_no = 1;
UPDATE Account SET balance = balance + 300 WHERE acc_no = 2;
COMMIT;
SELECT * FROM Account ORDER BY acc_no;

-- E2: Failed transfer is cancelled with ROLLBACK
-- (In MySQL a failing statement is undone alone; the transaction stays open,
--  so we ROLLBACK explicitly to cancel the credit that already happened.)
SELECT '--- E2: transfer 5000 (more than balance) fails, ROLLBACK ---' AS info;
START TRANSACTION;
UPDATE Account SET balance = balance + 5000 WHERE acc_no = 2;         -- credit first
CALL try_run('UPDATE Account SET balance = balance - 5000 WHERE acc_no = 1');   -- debit fails (CHECK)
SELECT 'inside transaction, before ROLLBACK (Rohan wrongly credited)' AS info;
SELECT * FROM Account ORDER BY acc_no;
ROLLBACK;
SELECT 'after ROLLBACK (back to the committed state)' AS info;
SELECT * FROM Account ORDER BY acc_no;

-- E3: Lost-update avoidance - atomic expression (single statement, row lock held)
SELECT '--- E3: atomic increments (no read-then-write gap) ---' AS info;
START TRANSACTION;
UPDATE Account SET balance = balance + 200 WHERE acc_no = 1;         -- T1 deposit
UPDATE Account SET balance = balance - 100 WHERE acc_no = 1;         -- T2 withdrawal
COMMIT;
SELECT * FROM Account WHERE acc_no = 1;

-- E4: Pessimistic locking (strict 2PL style) with SELECT ... FOR UPDATE
SELECT '--- E4: SELECT ... FOR UPDATE ---' AS info;
START TRANSACTION;
SELECT balance FROM Account WHERE acc_no = 1 FOR UPDATE;   -- exclusive row lock; others wait
UPDATE Account SET balance = balance + 50 WHERE acc_no = 1;
COMMIT;                                                    -- lock released here
SELECT * FROM Account WHERE acc_no = 1;

/* Two-connection reproduction (open two query tabs in Workbench, each its own connection):
   Tab 1: START TRANSACTION; SELECT balance FROM bank.Account WHERE acc_no=1 FOR UPDATE;
   Tab 2: START TRANSACTION; SELECT balance FROM bank.Account WHERE acc_no=1 FOR UPDATE;  -- BLOCKS
   Tab 1: UPDATE bank.Account SET balance=balance+200 WHERE acc_no=1; COMMIT;
   Tab 2: (now proceeds and sees the committed value) ... COMMIT;
   Without FOR UPDATE, a plain SELECT then UPDATE balance = <value read> from both tabs
   reproduces the lost update described in Part A. */
