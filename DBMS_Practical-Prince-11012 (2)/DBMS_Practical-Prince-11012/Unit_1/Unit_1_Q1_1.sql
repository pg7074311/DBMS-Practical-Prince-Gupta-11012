-- ============================================================
-- Name           : <YourName>
-- Roll Number    : <RollNo>
-- Unit Number    : 1
-- Question Number: 1.1
-- Practical Title: University Database Blueprint
-- Platform       : MySQL 8.0 (MySQL Workbench)
-- ============================================================

DROP DATABASE IF EXISTS uni;
CREATE DATABASE uni;
USE uni;

/* ------------------------------------------------------------
   PART A: DATABASE USERS, RESPONSIBILITIES, REQUIRED DATA
   ------------------------------------------------------------
   Administrator (DBA)  : creates schema, manages users/roles, backup, tuning
                          -> all tables (full access)
   Faculty              : marks attendance/grades for own courses
                          -> Course, Enrollment (UPDATE grade), Student (SELECT)
   Student              : views own profile, courses, grades
                          -> own rows of Student, Enrollment, Course (SELECT)
   Examination Cell     : publishes results, verifies grades
                          -> Enrollment (SELECT/UPDATE grade), Student, Course

   PART B: THREE-SCHEMA ARCHITECTURE
   ------------------------------------------------------------
   EXTERNAL LEVEL (views)   : student_view, exam_cell_view
   CONCEPTUAL LEVEL         : tables Department, Student, Course, Enrollment
   INTERNAL LEVEL           : InnoDB tablespace files, B-tree indexes

       [Student View] [Faculty View] [Exam Cell View]    <- External
                    \        |        /
                  [ Logical Schema (tables) ]            <- Conceptual
                             |
                  [ Files, indexes, storage ]            <- Internal
   ------------------------------------------------------------ */

-- PART C: LOGICAL (CONCEPTUAL) SCHEMA
CREATE TABLE Department (
    dept_id    INT AUTO_INCREMENT PRIMARY KEY,
    dept_name  VARCHAR(60)  NOT NULL UNIQUE
);

CREATE TABLE Student (
    student_id INT AUTO_INCREMENT PRIMARY KEY,
    name       VARCHAR(80)  NOT NULL,
    email      VARCHAR(100) UNIQUE,
    dept_id    INT          NOT NULL,
    FOREIGN KEY (dept_id) REFERENCES Department(dept_id)
);

CREATE TABLE Course (
    course_id  INT AUTO_INCREMENT PRIMARY KEY,
    title      VARCHAR(100) NOT NULL,
    credits    INT          NOT NULL CHECK (credits BETWEEN 1 AND 6),
    dept_id    INT          NOT NULL,
    FOREIGN KEY (dept_id) REFERENCES Department(dept_id)
);

CREATE TABLE Enrollment (
    student_id INT NOT NULL,
    course_id  INT NOT NULL,
    grade      VARCHAR(2) CHECK (grade IN ('A+','A','B+','B','C','D','F')),
    PRIMARY KEY (student_id, course_id),
    FOREIGN KEY (student_id) REFERENCES Student(student_id) ON DELETE CASCADE,
    FOREIGN KEY (course_id)  REFERENCES Course(course_id)   ON DELETE CASCADE
);

INSERT INTO Department(dept_name) VALUES ('Computer Science'),('Mathematics');
INSERT INTO Student(name,email,dept_id) VALUES
 ('Asha Verma','asha@uni.edu',1),('Rohan Mehta','rohan@uni.edu',1),('Neha Singh','neha@uni.edu',2);
INSERT INTO Course(title,credits,dept_id) VALUES
 ('Database Systems',4,1),('Linear Algebra',3,2);
INSERT INTO Enrollment VALUES (1,1,'A'),(2,1,'B+'),(3,2,'A+');

-- PART D: EXTERNAL LEVEL (VIEWS)
CREATE VIEW student_view AS
SELECT s.student_id, s.name, c.title AS course, e.grade
FROM Student s
JOIN Enrollment e ON e.student_id = s.student_id
JOIN Course c     ON c.course_id  = e.course_id;

CREATE VIEW exam_cell_view AS
SELECT d.dept_name, c.title, COUNT(*) AS students, COUNT(e.grade) AS graded
FROM Enrollment e
JOIN Course c     ON c.course_id = e.course_id
JOIN Department d ON d.dept_id   = c.dept_id
GROUP BY d.dept_name, c.title;

SELECT '--- student_view (external level) ---' AS info;
SELECT * FROM student_view;
SELECT '--- exam_cell_view (external level) ---' AS info;
SELECT * FROM exam_cell_view;

/* ------------------------------------------------------------
   PART E: DATA INDEPENDENCE DEMONSTRATION
   ------------------------------------------------------------ */

-- LOGICAL data independence: conceptual schema changes, external view survives.
ALTER TABLE Student ADD COLUMN phone VARCHAR(15);         -- new attribute
SELECT '--- after ALTER TABLE: student_view still works unchanged ---' AS info;
SELECT * FROM student_view;

-- PHYSICAL data independence: change storage/access path, queries unchanged.
SELECT '--- EXPLAIN before index on name (full table scan, type=ALL) ---' AS info;
EXPLAIN SELECT * FROM Student WHERE name = 'Asha Verma';
CREATE INDEX idx_student_name ON Student(name);           -- internal change only
SELECT '--- EXPLAIN after index (type=ref, key=idx_student_name) ---' AS info;
EXPLAIN SELECT * FROM Student WHERE name = 'Asha Verma';
SELECT '--- same query, same result ---' AS info;
SELECT * FROM Student WHERE name = 'Asha Verma';

/* Explanation:
   - Adding 'phone' (logical change) did not break student_view or user programs.
   - Adding an index (physical change) changed how data is accessed, not what
     applications write. This is how the DBMS reduces future change impact. */
