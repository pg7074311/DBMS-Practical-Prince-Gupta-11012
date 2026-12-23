-- ============================================================
-- Name           : <YourName>
-- Roll Number    : <RollNo>
-- Unit Number    : 2
-- Question Number: 2.2
-- Practical Title: Relational Model, Keys & Integrity Constraints
-- Platform       : MySQL 8.0 (MySQL Workbench)
-- ============================================================

DROP DATABASE IF EXISTS exam_system;
CREATE DATABASE exam_system;
USE exam_system;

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

/* ------------------------------------------------------------
   KEYS
   Student         : candidate keys {student_id}, {email}        -> PK student_id
   Subject         : candidate keys {subject_id}, {subject_code} -> PK subject_id
   Exam            : candidate keys {exam_id}, {subject_id, exam_date, exam_type}
                     -> PK exam_id
   Question        : {question_id}; {exam_id, q_no}              -> PK question_id
   Student_Response: {student_id, question_id} (composite)       -> PK
   Foreign keys: Exam.subject_id, Question.exam_id,
                 Student_Response.student_id, Student_Response.question_id
   ------------------------------------------------------------ */

CREATE TABLE Student (
    student_id INT PRIMARY KEY,                               -- entity integrity
    name       VARCHAR(80)  NOT NULL,
    email      VARCHAR(100) NOT NULL UNIQUE
               CHECK (email LIKE '%_@_%._%')                  -- domain integrity
);
CREATE TABLE Subject (
    subject_id   INT PRIMARY KEY,
    subject_code VARCHAR(10) NOT NULL UNIQUE,
    name         VARCHAR(80) NOT NULL
);
CREATE TABLE Exam (
    exam_id    INT PRIMARY KEY,
    subject_id INT NOT NULL,
    exam_date  DATE NOT NULL,
    exam_type  VARCHAR(10) NOT NULL CHECK (exam_type IN ('MIDTERM','FINAL','QUIZ')),
    max_marks  INT NOT NULL CHECK (max_marks > 0),
    UNIQUE (subject_id, exam_date, exam_type),
    FOREIGN KEY (subject_id) REFERENCES Subject(subject_id)   -- referential integrity
);
CREATE TABLE Question (
    question_id INT PRIMARY KEY,
    exam_id     INT NOT NULL,
    q_no        INT NOT NULL CHECK (q_no > 0),
    q_text      TEXT NOT NULL,
    correct_opt CHAR(1) NOT NULL CHECK (correct_opt IN ('A','B','C','D')),
    marks       INT NOT NULL CHECK (marks > 0),
    UNIQUE (exam_id, q_no),
    FOREIGN KEY (exam_id) REFERENCES Exam(exam_id) ON DELETE CASCADE
);
CREATE TABLE Student_Response (
    student_id  INT NOT NULL,
    question_id INT NOT NULL,
    chosen_opt  CHAR(1) CHECK (chosen_opt IN ('A','B','C','D')),
    PRIMARY KEY (student_id, question_id),
    FOREIGN KEY (student_id)  REFERENCES Student(student_id),
    FOREIGN KEY (question_id) REFERENCES Question(question_id)
);

INSERT INTO Student VALUES (1,'Asha Verma','asha@uni.edu'),(2,'Rohan Mehta','rohan@uni.edu');
INSERT INTO Subject VALUES (10,'CS301','Database Systems'),(11,'MA201','Linear Algebra');
INSERT INTO Exam VALUES (100,10,'2026-12-30','FINAL',50);
INSERT INTO Question VALUES (1000,100,1,'Which key uniquely identifies a row?','A',5),
                            (1001,100,2,'SQL stands for?','B',5);
INSERT INTO Student_Response VALUES (1,1000,'A'),(1,1001,'C'),(2,1000,'A');

SELECT '--- Valid data: scores per student ---' AS info;
SELECT s.name, SUM(CASE WHEN r.chosen_opt = q.correct_opt THEN q.marks ELSE 0 END) AS score
FROM Student_Response r
JOIN Student s  ON s.student_id  = r.student_id
JOIN Question q ON q.question_id = r.question_id
GROUP BY s.name ORDER BY s.name;

/* ------------------------------------------------------------
   INVALID CASES (each should be REJECTED)
   ------------------------------------------------------------ */

SELECT 'Case 1 (entity integrity): duplicate primary key 1' AS info;
CALL try_run('INSERT INTO Student VALUES (1,''Duplicate'',''dup@uni.edu'')');

SELECT 'Case 2 (referential integrity): response for non-existent question' AS info;
CALL try_run('INSERT INTO Student_Response VALUES (1,9999,''A'')');

SELECT 'Case 3 (domain integrity): option E not in {A,B,C,D}' AS info;
CALL try_run('UPDATE Student_Response SET chosen_opt = ''E'' WHERE student_id = 1 AND question_id = 1000');

SELECT 'Case 4 (referential integrity): delete subject used by an exam' AS info;
CALL try_run('DELETE FROM Subject WHERE subject_id = 10');

SELECT 'Case 5 (entity integrity): NULL primary key' AS info;
CALL try_run('INSERT INTO Student VALUES (NULL,''No Key'',''nokey@uni.edu'')');

/* Explanation:
   1 violates PK uniqueness; 2 and 4 violate FK rules (child row without parent /
   parent with children); 3 violates the CHECK domain; 5 violates the PK NOT NULL rule. */
