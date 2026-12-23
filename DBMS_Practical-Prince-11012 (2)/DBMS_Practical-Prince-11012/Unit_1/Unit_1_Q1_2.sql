-- ============================================================
-- Name           : <YourName>
-- Roll Number    : <RollNo>
-- Unit Number    : 1
-- Question Number: 1.2
-- Practical Title: Relational Database Design for a Clinic
-- Platform       : MySQL 8.0 (MySQL Workbench)
-- ============================================================

DROP DATABASE IF EXISTS clinic;
CREATE DATABASE clinic;
USE clinic;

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
   DATA DICTIONARY (entity | attribute | type | constraint | meaning)
   Patient      patient_id INT PK | name VARCHAR(80) NN | dob DATE | phone VARCHAR(15) UNIQUE
   Doctor       doctor_id INT PK  | name VARCHAR(80) NN | specialization VARCHAR(60) NN
   Appointment  appt_id INT PK | patient_id FK | doctor_id FK | appt_time DATETIME NN | status
   Prescription presc_id INT PK | appt_id FK | medicine VARCHAR(100) NN | dosage VARCHAR(50)
   Billing      bill_id INT PK  | appt_id FK UNIQUE | amount DECIMAL(10,2) CHECK >= 0 | paid BOOLEAN
   ------------------------------------------------------------ */

CREATE TABLE Patient (
    patient_id INT AUTO_INCREMENT PRIMARY KEY,
    name       VARCHAR(80) NOT NULL,
    dob        DATE,
    phone      VARCHAR(15) UNIQUE
);
CREATE TABLE Doctor (
    doctor_id      INT AUTO_INCREMENT PRIMARY KEY,
    name           VARCHAR(80) NOT NULL,
    specialization VARCHAR(60) NOT NULL
);
CREATE TABLE Appointment (
    appt_id    INT AUTO_INCREMENT PRIMARY KEY,
    patient_id INT NOT NULL,
    doctor_id  INT NOT NULL,
    appt_time  DATETIME NOT NULL,
    status     VARCHAR(12) NOT NULL DEFAULT 'BOOKED'
               CHECK (status IN ('BOOKED','DONE','CANCELLED')),
    UNIQUE (doctor_id, appt_time),               -- no double booking
    FOREIGN KEY (patient_id) REFERENCES Patient(patient_id),
    FOREIGN KEY (doctor_id)  REFERENCES Doctor(doctor_id)
);
CREATE TABLE Prescription (
    presc_id INT AUTO_INCREMENT PRIMARY KEY,
    appt_id  INT NOT NULL,
    medicine VARCHAR(100) NOT NULL,
    dosage   VARCHAR(50),
    FOREIGN KEY (appt_id) REFERENCES Appointment(appt_id)
);
CREATE TABLE Billing (
    bill_id INT AUTO_INCREMENT PRIMARY KEY,
    appt_id INT NOT NULL UNIQUE,
    amount  DECIMAL(10,2) NOT NULL CHECK (amount >= 0),
    paid    BOOLEAN NOT NULL DEFAULT FALSE,
    FOREIGN KEY (appt_id) REFERENCES Appointment(appt_id)
);

-- SCHEMA vs INSTANCE:
--   Schema   = the CREATE TABLE definitions above (changes rarely).
--   Instance = the rows currently stored (changes constantly) - shown below.
INSERT INTO Patient(name,dob,phone) VALUES
 ('Meena Rao','1990-05-14','9000000001'),('Karan Shah','1985-11-02','9000000002');
INSERT INTO Doctor(name,specialization) VALUES
 ('Dr. Iyer','General Medicine'),('Dr. Das','Dermatology');
INSERT INTO Appointment(patient_id,doctor_id,appt_time,status) VALUES
 (1,1,'2026-12-22 10:00','DONE'),(2,2,'2026-12-22 11:00','BOOKED'),(1,2,'2026-12-23 09:30','BOOKED');
INSERT INTO Prescription(appt_id,medicine,dosage) VALUES (1,'Paracetamol 500mg','1 tab twice daily');
INSERT INTO Billing(appt_id,amount,paid) VALUES (1,500.00,TRUE),(2,800.00,FALSE);

SELECT '--- Instance: appointments with names ---' AS info;
SELECT a.appt_id, p.name AS patient, d.name AS doctor, a.appt_time, a.status
FROM Appointment a
JOIN Patient p ON p.patient_id = a.patient_id
JOIN Doctor  d ON d.doctor_id  = a.doctor_id
ORDER BY a.appt_id;

SELECT '--- Unpaid bills ---' AS info;
SELECT p.name, b.amount
FROM Billing b
JOIN Appointment a ON a.appt_id = b.appt_id
JOIN Patient p     ON p.patient_id = a.patient_id
WHERE NOT b.paid;

/* ------------------------------------------------------------
   WHY DBMS OVER INDEPENDENT FILES
   - Redundancy   : patient details stored once, referenced by key (not copied per file).
   - Consistency  : FK/CHECK/UNIQUE enforce rules (see rejected inserts below).
   - Concurrency  : InnoDB row locks + MVCC let many receptionists book at once.
   - Recovery     : redo/undo logs + backups restore data after a crash; flat files
                    can be left half-written.
   ------------------------------------------------------------ */

SELECT '=== Expected errors (consistency enforcement) ===' AS info;
CALL try_run('INSERT INTO Appointment(patient_id,doctor_id,appt_time) VALUES (99,1,''2026-12-25 10:00'')');  -- FK
CALL try_run('INSERT INTO Appointment(patient_id,doctor_id,appt_time) VALUES (2,1,''2026-12-22 10:00'')');   -- UNIQUE (double booking)
CALL try_run('INSERT INTO Billing(appt_id,amount) VALUES (3,-5)');                                           -- CHECK
