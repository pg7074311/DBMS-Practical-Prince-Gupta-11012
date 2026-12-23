-- ============================================================
-- Name           : <YourName>
-- Roll Number    : <RollNo>
-- Unit Number    : 3
-- Question Number: 3.1
-- Practical Title: Academic Records: DDL, DML & Constraints
-- Platform       : MySQL 8.0 (MySQL Workbench)
-- ============================================================

DROP DATABASE IF EXISTS academic;
CREATE DATABASE academic;
USE academic;

-- Workbench "Safe Updates" blocks UPDATE/DELETE without a key in WHERE; turn it off for this session.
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

-- ---------------- DDL ----------------
CREATE TABLE Department (
    dept_id   INT AUTO_INCREMENT PRIMARY KEY,
    dept_name VARCHAR(60) NOT NULL UNIQUE,
    building  VARCHAR(40)
);
CREATE TABLE Faculty (
    faculty_id INT AUTO_INCREMENT PRIMARY KEY,
    name       VARCHAR(80) NOT NULL,
    email      VARCHAR(100) NOT NULL UNIQUE,
    salary     DECIMAL(10,2) CHECK (salary > 0),
    dept_id    INT NOT NULL,
    FOREIGN KEY (dept_id) REFERENCES Department(dept_id)
);
CREATE TABLE Student (
    student_id INT AUTO_INCREMENT PRIMARY KEY,
    name       VARCHAR(80) NOT NULL,
    email      VARCHAR(100) NOT NULL UNIQUE,
    age        INT CHECK (age BETWEEN 16 AND 60),
    cgpa       DECIMAL(4,2) CHECK (cgpa BETWEEN 0 AND 10),
    dept_id    INT NOT NULL,
    FOREIGN KEY (dept_id) REFERENCES Department(dept_id)
);
CREATE TABLE Course (
    course_id  INT AUTO_INCREMENT PRIMARY KEY,
    title      VARCHAR(100) NOT NULL,
    credits    INT NOT NULL CHECK (credits BETWEEN 1 AND 6),
    dept_id    INT NOT NULL,
    faculty_id INT,
    FOREIGN KEY (dept_id)    REFERENCES Department(dept_id),
    FOREIGN KEY (faculty_id) REFERENCES Faculty(faculty_id) ON DELETE SET NULL
);
CREATE TABLE Enrollment (
    student_id INT NOT NULL,
    course_id  INT NOT NULL,
    grade      VARCHAR(2) CHECK (grade IN ('A+','A','B+','B','C','D','F')),
    PRIMARY KEY (student_id, course_id),
    FOREIGN KEY (student_id) REFERENCES Student(student_id) ON DELETE CASCADE,
    FOREIGN KEY (course_id)  REFERENCES Course(course_id)
);

-- ---------------- DML: sample data ----------------
INSERT INTO Department(dept_name,building) VALUES
 ('Computer Science','Block A'),('Mathematics','Block B'),('Physics','Block C');

INSERT INTO Faculty(name,email,salary,dept_id) VALUES
 ('Dr. Iyer','iyer@uni.edu',90000,1),('Dr. Rao','rao@uni.edu',85000,1),
 ('Dr. Khan','khan@uni.edu',80000,2),('Dr. Das','das@uni.edu',82000,3);

INSERT INTO Student(name,email,age,cgpa,dept_id) VALUES
 ('Asha Verma','asha@uni.edu',20,8.9,1),('Rohan Mehta','rohan@uni.edu',21,7.4,1),
 ('Neha Singh','neha@uni.edu',19,8.1,2),('Vikram Patel','vikram@uni.edu',22,6.8,3),
 ('Sara Khan','sara@uni.edu',20,9.2,1),('Arjun Nair','arjun@uni.edu',21,7.9,2),
 ('Priya Joshi','priya@uni.edu',20,8.5,3),('Dev Malhotra','dev@uni.edu',23,6.1,1);

INSERT INTO Course(title,credits,dept_id,faculty_id) VALUES
 ('Database Systems',4,1,1),('Operating Systems',4,1,2),('Linear Algebra',3,2,3),
 ('Calculus',3,2,3),('Quantum Physics',4,3,4),('Data Structures',4,1,2);

INSERT INTO Enrollment VALUES
 (1,1,'A'),(1,2,'A+'),(1,6,'B+'),(2,1,'B'),(2,6,'C'),(3,3,'A'),
 (3,4,'B+'),(4,5,'B'),(5,1,'A+'),(5,2,'A'),(6,3,'B'),(7,5,'A');

SELECT '--- Row counts ---' AS info;
SELECT 'students' AS tbl, COUNT(*) AS cnt FROM Student UNION ALL SELECT 'departments',COUNT(*) FROM Department
UNION ALL SELECT 'faculty',COUNT(*) FROM Faculty UNION ALL SELECT 'courses',COUNT(*) FROM Course
UNION ALL SELECT 'enrollments',COUNT(*) FROM Enrollment;

-- ---------------- ALTER operations ----------------
ALTER TABLE Student ADD COLUMN phone VARCHAR(15);
ALTER TABLE Student MODIFY COLUMN name VARCHAR(100) NOT NULL;
ALTER TABLE Course  ADD CONSTRAINT uq_course_title UNIQUE (title);
ALTER TABLE Student RENAME COLUMN phone TO contact_no;
ALTER TABLE Student DROP COLUMN contact_no;

-- ---------------- UPDATE ----------------
UPDATE Student SET cgpa = 8.0 WHERE name = 'Rohan Mehta';
UPDATE Faculty SET salary = salary * 1.10 WHERE dept_id = 1;
UPDATE Enrollment SET grade = 'A' WHERE student_id = 2 AND course_id = 1;

SELECT '--- After updates ---' AS info;
SELECT name, cgpa FROM Student WHERE name = 'Rohan Mehta';
SELECT name, salary FROM Faculty ORDER BY faculty_id;

-- ---------------- Safe DELETE ----------------
-- Child rows first, then the parent, inside a transaction.
START TRANSACTION;
DELETE FROM Enrollment WHERE student_id = 8;     -- Dev has none; harmless
DELETE FROM Student    WHERE student_id = 8;
SELECT COUNT(*) AS students_after_delete FROM Student;
COMMIT;

-- ---------------- Constraint violations (expected to be REJECTED) ----------------
SELECT 'Violation: duplicate email (UNIQUE)' AS info;
CALL try_run('INSERT INTO Student(name,email,age,cgpa,dept_id) VALUES (''X'',''asha@uni.edu'',20,7,1)');
SELECT 'Violation: cgpa 12 (CHECK)' AS info;
CALL try_run('INSERT INTO Student(name,email,age,cgpa,dept_id) VALUES (''Y'',''y@uni.edu'',20,12,1)');
SELECT 'Violation: NULL name (NOT NULL)' AS info;
CALL try_run('INSERT INTO Student(name,email,age,cgpa,dept_id) VALUES (NULL,''z@uni.edu'',20,7,1)');
SELECT 'Violation: unknown department (FOREIGN KEY)' AS info;
CALL try_run('INSERT INTO Student(name,email,age,cgpa,dept_id) VALUES (''W'',''w@uni.edu'',20,7,99)');
SELECT 'Violation: delete department that is still referenced (FOREIGN KEY)' AS info;
CALL try_run('DELETE FROM Department WHERE dept_id = 1');

-- ---------------- DROP ----------------
CREATE TABLE temp_demo(id INT);
DROP TABLE temp_demo;
SELECT 'temp_demo table created and dropped' AS info;
