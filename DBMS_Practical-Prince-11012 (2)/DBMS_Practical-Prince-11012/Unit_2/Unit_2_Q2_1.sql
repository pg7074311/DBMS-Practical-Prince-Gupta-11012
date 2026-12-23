-- ============================================================
-- Name           : <YourName>
-- Roll Number    : <RollNo>
-- Unit Number    : 2
-- Question Number: 2.1
-- Practical Title: ER Model for a Campus Placement System
-- Platform       : MySQL 8.0 (MySQL Workbench)
-- ============================================================

DROP DATABASE IF EXISTS placement;
CREATE DATABASE placement;
USE placement;

/* ------------------------------------------------------------
   ER DESIGN (text form)
   Entities : Student, Department, Company, Job, Application, Interview
   Attributes:
     Student    : student_id (KEY), name (COMPOSITE: first_name,last_name),
                  phone (MULTIVALUED -> Student_Phone), dob, cgpa,
                  age (DERIVED from dob - not stored, exposed by a view)
     Department : dept_id (KEY), dept_name
     Company    : company_id (KEY), name, city
     Job        : job_id (KEY), title, package_lpa, min_cgpa
   Relationships & cardinality:
     Department 1 --- N Student   (student: TOTAL participation, dept: partial)
     Company    1 --- N Job       (job: TOTAL participation)
     Student    M --- N Job       => resolved by associative entity APPLICATION
     Application 1 --- N Interview (interview rounds; Interview is a weak entity)
   ------------------------------------------------------------ */

CREATE TABLE Department (
    dept_id   INT AUTO_INCREMENT PRIMARY KEY,
    dept_name VARCHAR(60) NOT NULL UNIQUE
);

CREATE TABLE Student (
    student_id INT AUTO_INCREMENT PRIMARY KEY,
    first_name VARCHAR(40) NOT NULL,             -- composite attribute split
    last_name  VARCHAR(40) NOT NULL,
    dob        DATE NOT NULL,
    cgpa       DECIMAL(4,2) CHECK (cgpa BETWEEN 0 AND 10),
    dept_id    INT NOT NULL,                     -- total participation
    FOREIGN KEY (dept_id) REFERENCES Department(dept_id)
);

CREATE TABLE Student_Phone (                     -- multivalued attribute
    student_id INT,
    phone      VARCHAR(15),
    PRIMARY KEY (student_id, phone),
    FOREIGN KEY (student_id) REFERENCES Student(student_id) ON DELETE CASCADE
);

CREATE TABLE Company (
    company_id INT AUTO_INCREMENT PRIMARY KEY,
    name       VARCHAR(80) NOT NULL UNIQUE,
    city       VARCHAR(50)
);

CREATE TABLE Job (
    job_id      INT AUTO_INCREMENT PRIMARY KEY,
    company_id  INT NOT NULL,
    title       VARCHAR(80) NOT NULL,
    package_lpa DECIMAL(5,2) CHECK (package_lpa > 0),
    min_cgpa    DECIMAL(4,2) DEFAULT 0,
    FOREIGN KEY (company_id) REFERENCES Company(company_id)
);

CREATE TABLE Application (                       -- associative entity for Student M:N Job
    application_id INT AUTO_INCREMENT PRIMARY KEY,
    student_id     INT NOT NULL,
    job_id         INT NOT NULL,
    applied_on     DATE NOT NULL DEFAULT (CURRENT_DATE),
    status         VARCHAR(12) NOT NULL DEFAULT 'APPLIED'
                   CHECK (status IN ('APPLIED','SHORTLISTED','SELECTED','REJECTED')),
    UNIQUE (student_id, job_id),
    FOREIGN KEY (student_id) REFERENCES Student(student_id),
    FOREIGN KEY (job_id)     REFERENCES Job(job_id)
);

CREATE TABLE Interview (
    application_id INT,
    round_no       INT CHECK (round_no > 0),
    scheduled_at   DATETIME NOT NULL,
    outcome        VARCHAR(10) DEFAULT 'PENDING' CHECK (outcome IN ('PASS','FAIL','PENDING')),
    PRIMARY KEY (application_id, round_no),      -- weak entity key
    FOREIGN KEY (application_id) REFERENCES Application(application_id) ON DELETE CASCADE
);

-- Derived attribute exposed through a view
CREATE VIEW Student_v AS
SELECT s.*, TIMESTAMPDIFF(YEAR, s.dob, CURDATE()) AS age FROM Student s;

-- Sample data
INSERT INTO Department(dept_name) VALUES ('CSE'),('ECE');
INSERT INTO Student(first_name,last_name,dob,cgpa,dept_id) VALUES
 ('Asha','Verma','2004-03-10',8.9,1),('Rohan','Mehta','2003-07-21',7.4,1),('Neha','Singh','2004-01-15',8.1,2);
INSERT INTO Student_Phone VALUES (1,'9111111111'),(1,'9222222222'),(2,'9333333333');
INSERT INTO Company(name,city) VALUES ('TechNova','Bengaluru'),('DataWorks','Pune');
INSERT INTO Job(company_id,title,package_lpa,min_cgpa) VALUES
 (1,'Software Engineer',12,8.0),(2,'Data Analyst',8,7.0);
INSERT INTO Application(student_id,job_id,status) VALUES
 (1,1,'SHORTLISTED'),(2,2,'APPLIED'),(3,2,'SHORTLISTED'),(1,2,'APPLIED');
INSERT INTO Interview VALUES (1,1,'2026-12-28 10:00','PASS'),(1,2,'2026-12-29 11:00','PENDING'),
                             (3,1,'2026-12-28 14:00','PENDING');

SELECT '--- Students with derived age and multivalued phones ---' AS info;
SELECT v.student_id, CONCAT(v.first_name,' ',v.last_name) AS name, v.age,
       GROUP_CONCAT(p.phone ORDER BY p.phone SEPARATOR ', ') AS phones
FROM Student_v v LEFT JOIN Student_Phone p ON p.student_id = v.student_id
GROUP BY v.student_id, v.first_name, v.last_name, v.age
ORDER BY v.student_id;

SELECT '--- Applications with student, company, job (M:N resolved) ---' AS info;
SELECT s.first_name, c.name AS company, j.title, a.status
FROM Application a
JOIN Student s ON s.student_id = a.student_id
JOIN Job j     ON j.job_id     = a.job_id
JOIN Company c ON c.company_id = j.company_id
ORDER BY a.application_id;

SELECT '--- Interview schedule ---' AS info;
SELECT s.first_name, j.title, i.round_no, i.scheduled_at, i.outcome
FROM Interview i
JOIN Application a ON a.application_id = i.application_id
JOIN Student s     ON s.student_id = a.student_id
JOIN Job j         ON j.job_id = a.job_id
ORDER BY s.first_name, i.round_no;
