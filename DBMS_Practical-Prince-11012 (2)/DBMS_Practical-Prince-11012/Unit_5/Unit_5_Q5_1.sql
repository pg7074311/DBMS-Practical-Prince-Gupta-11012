-- ============================================================
-- Name           : <YourName>
-- Roll Number    : <RollNo>
-- Unit Number    : 5
-- Question Number: 5.1
-- Practical Title: PL/pgSQL Stored Procedure & Function Toolkit (implemented with MySQL stored routines)
-- Platform       : MySQL 8.0 (MySQL Workbench)
-- ============================================================

DROP DATABASE IF EXISTS payroll;
CREATE DATABASE payroll;
USE payroll;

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

CREATE TABLE Employee (
    emp_id     INT AUTO_INCREMENT PRIMARY KEY,
    name       VARCHAR(80) NOT NULL,
    dept_id    INT NOT NULL,
    basic_pay  DECIMAL(10,2) NOT NULL CHECK (basic_pay > 0),
    allowances DECIMAL(10,2) NOT NULL DEFAULT 0 CHECK (allowances >= 0),
    deductions DECIMAL(10,2) NOT NULL DEFAULT 0 CHECK (deductions >= 0),
    active     BOOLEAN NOT NULL DEFAULT TRUE
);
CREATE TABLE Salary_Transaction (
    txn_id       INT AUTO_INCREMENT PRIMARY KEY,
    emp_id       INT NOT NULL,
    pay_month    DATE NOT NULL,                      -- first day of month
    net_salary   DECIMAL(12,2) NOT NULL,
    processed_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
    UNIQUE (emp_id, pay_month),
    FOREIGN KEY (emp_id) REFERENCES Employee(emp_id)
);

INSERT INTO Employee(name,dept_id,basic_pay,allowances,deductions) VALUES
 ('Asha',1,50000,10000,5000),('Rohan',1,40000,8000,4000),('Neha',1,60000,12000,7000),
 ('Vikram',2,45000,9000,4500),('Sara',2,55000,11000,6000);

DELIMITER $$

-- ---------------- FUNCTION ----------------
-- net = (basic + allowances) - deductions - tax slab; validates input with SIGNAL.
CREATE FUNCTION calc_net_salary(p_basic DECIMAL(10,2), p_allow DECIMAL(10,2), p_deduct DECIMAL(10,2))
RETURNS DECIMAL(12,2)
DETERMINISTIC
BEGIN
    DECLARE v_gross DECIMAL(12,2);
    DECLARE v_tax   DECIMAL(12,2) DEFAULT 0;

    IF p_basic IS NULL OR p_basic <= 0 THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Invalid basic pay: must be greater than 0';
    END IF;

    SET v_gross = p_basic + IFNULL(p_allow, 0);
    IF v_gross > 100000 THEN
        SET v_tax = v_gross * 0.20;
    ELSEIF v_gross > 60000 THEN
        SET v_tax = v_gross * 0.10;
    ELSE
        SET v_tax = v_gross * 0.05;
    END IF;
    RETURN ROUND(v_gross - IFNULL(p_deduct, 0) - v_tax, 2);
END$$

-- ---------------- PROCEDURE (cursor + loop + IF/ELSE + handlers + OUT params) ----------------
CREATE PROCEDURE process_monthly_payroll(IN p_dept INT, IN p_month DATE,
                                         OUT p_processed INT, OUT p_skipped INT)
BEGIN
    DECLARE v_done  INT DEFAULT 0;
    DECLARE v_dup   INT DEFAULT 0;
    DECLARE v_id    INT;
    DECLARE v_basic, v_allow, v_ded DECIMAL(10,2);
    DECLARE v_net   DECIMAL(12,2);
    DECLARE v_month DATE;
    DECLARE v_msg   VARCHAR(100);

    DECLARE cur CURSOR FOR
        SELECT emp_id, basic_pay, allowances, deductions
        FROM Employee WHERE dept_id = p_dept AND active ORDER BY emp_id;
    DECLARE CONTINUE HANDLER FOR NOT FOUND SET v_done = 1;      -- end of cursor
    DECLARE CONTINUE HANDLER FOR 1062 SET v_dup = 1;            -- duplicate payroll row

    SET p_processed = 0;
    SET p_skipped   = 0;
    SET v_month = DATE_SUB(p_month, INTERVAL DAYOFMONTH(p_month) - 1 DAY);   -- first of month

    IF NOT EXISTS (SELECT 1 FROM Employee WHERE dept_id = p_dept) THEN
        SET v_msg = CONCAT('Department ', p_dept, ' has no employees');
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = v_msg;
    END IF;

    OPEN cur;
    read_loop: LOOP
        FETCH cur INTO v_id, v_basic, v_allow, v_ded;
        IF v_done = 1 THEN LEAVE read_loop; END IF;

        SET v_dup = 0;
        SET v_net = calc_net_salary(v_basic, v_allow, v_ded);
        IF v_net < 0 THEN
            SET p_skipped = p_skipped + 1;                      -- negative net: skip
        ELSE
            INSERT INTO Salary_Transaction(emp_id, pay_month, net_salary) VALUES (v_id, v_month, v_net);
            IF v_dup = 1 THEN
                SET p_skipped = p_skipped + 1;                  -- already processed this month
            ELSE
                SET p_processed = p_processed + 1;
            END IF;
        END IF;
    END LOOP;
    CLOSE cur;
END$$

-- ---------------- CURSOR-BASED REPORT ----------------
CREATE PROCEDURE payroll_report(IN p_dept INT)
BEGIN
    DECLARE v_done INT DEFAULT 0;
    DECLARE v_name VARCHAR(80);
    DECLARE v_basic, v_allow, v_ded DECIMAL(10,2);
    DECLARE cur CURSOR FOR
        SELECT name, basic_pay, allowances, deductions FROM Employee WHERE dept_id = p_dept ORDER BY name;
    DECLARE CONTINUE HANDLER FOR NOT FOUND SET v_done = 1;

    DROP TEMPORARY TABLE IF EXISTS tmp_report;
    CREATE TEMPORARY TABLE tmp_report (emp_name VARCHAR(80), net DECIMAL(12,2));

    OPEN cur;
    rep_loop: LOOP
        FETCH cur INTO v_name, v_basic, v_allow, v_ded;
        IF v_done = 1 THEN LEAVE rep_loop; END IF;
        INSERT INTO tmp_report VALUES (v_name, calc_net_salary(v_basic, v_allow, v_ded));
    END LOOP;
    CLOSE cur;

    SELECT * FROM tmp_report;
    DROP TEMPORARY TABLE tmp_report;
END$$

DELIMITER ;

-- ---------------- TESTS ----------------
SELECT '--- Function test (valid): 50000, 10000, 5000 ---' AS info;
SELECT calc_net_salary(50000,10000,5000) AS net;

SELECT '--- Function test (invalid basic = -1) -> expected error ---' AS info;
CALL try_run('SELECT calc_net_salary(-1,0,0)');

SELECT '--- Procedure: process dept 1 for Dec 2026 ---' AS info;
CALL process_monthly_payroll(1, '2026-12-15', @processed, @skipped);
SELECT @processed AS processed, @skipped AS skipped;
SELECT t.txn_id, e.name, t.pay_month, t.net_salary
FROM Salary_Transaction t JOIN Employee e ON e.emp_id = t.emp_id ORDER BY t.txn_id;

SELECT '--- Procedure: run again -> duplicates are skipped by the 1062 handler ---' AS info;
CALL process_monthly_payroll(1, '2026-12-15', @processed, @skipped);
SELECT @processed AS processed, @skipped AS skipped;

SELECT '--- Procedure: invalid department 99 -> expected error ---' AS info;
CALL try_run('CALL process_monthly_payroll(99, ''2026-12-15'', @p, @s)');

SELECT '--- Cursor report for dept 2 ---' AS info;
CALL payroll_report(2);
