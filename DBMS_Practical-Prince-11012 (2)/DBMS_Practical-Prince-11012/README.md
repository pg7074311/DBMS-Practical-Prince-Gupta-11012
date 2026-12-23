# DBMS Practical Assignment (MySQL Workbench version)

| Field | Details |
|---|---|
| **Name** | `Prince Gupta` |
| **Roll Number** | `RU-25-11012` |
| **Database Platform** | MySQL 8.0 (tested on 8.0.46), run from MySQL Workbench 8.0 |

## Practicals Attempted (exactly 2 per unit)

| Unit | Topic | Attempted | Script files |
|---|---|---|---|
| 1 | Introduction to Databases & Database Environment | **Q1.1**, **Q1.2** | `Unit_1/Unit_1_Q1_1.sql`, `Unit_1/Unit_1_Q1_2.sql` |
| 2 | ER Model & Relational Model | **Q2.1**, **Q2.2** | `Unit_2/Unit_2_Q2_1.sql`, `Unit_2/Unit_2_Q2_2.sql` |
| 3 | SQL Programming | **Q3.1**, **Q3.2** | `Unit_3/Unit_3_Q3_1.sql`, `Unit_3/Unit_3_Q3_2.sql` |
| 4 | Normalization & Transactions | **Q4.2**, **Q4.3** | `Unit_4/Unit_4_Q4_2.sql`, `Unit_4/Unit_4_Q4_3.sql` |
| 5 | Database Programming, Security & Modern Applications | **Q5.1**, **Q5.2** | `Unit_5/Unit_5_Q5_1.sql`, `Unit_5/Unit_5_Q5_2.sql` |

| Q | Title |
|---|---|
| 1.1 | University Database Blueprint |
| 1.2 | Relational Database Design for a Clinic |
| 2.1 | ER Model for a Campus Placement System |
| 2.2 | Relational Model, Keys & Integrity Constraints |
| 3.1 | Academic Records: DDL, DML & Constraints |
| 3.2 | Retail Analytics Using Joins, Subqueries & Aggregates |
| 4.2 | Normalization Case Study: 1NF to BCNF |
| 4.3 | Transaction Schedule & Concurrency Control Simulator |
| 5.1 | Stored Procedure & Function Toolkit (MySQL stored routines) |
| 5.2 | Automated Audit Trail Using Triggers |

## Folder Structure

```
DBMS-Practical-<YourName>-<RollNo>/
├── README.md
├── Unit_1/  Unit_1_Q1_1.sql, Unit_1_Q1_2.sql, outputs/
├── Unit_2/  Unit_2_Q2_1.sql, Unit_2_Q2_2.sql, outputs/
├── Unit_3/  Unit_3_Q3_1.sql, Unit_3_Q3_2.sql, outputs/
├── Unit_4/  Unit_4_Q4_2.sql, Unit_4_Q4_3.sql, outputs/
└── Unit_5/  Unit_5_Q5_1.sql, Unit_5_Q5_2.sql, outputs/
```

Each `outputs/` folder holds the text output (`<script>_output.txt`) of running the script on MySQL 8.0.
Unit 5 also has `Unit_5_Q5_2_role_tests_output.txt` (permitted/denied operations run as each user).

## How to Run in MySQL Workbench

1. Open Workbench and connect to your local server (e.g. `root@localhost`).
2. **File -> Open SQL Script...** and choose a `.sql` file from this repo.
3. Click the **lightning bolt** (Execute All). Results appear in tabs under *Result Grid*; the *Output* panel shows the action log.
4. Every script creates its **own database** (dropped and recreated each run), so scripts are independent and re-runnable.
5. To save evidence: take a screenshot of the Result Grid tabs, or use *Export* in the result panel, and place it in the unit's `outputs/` folder.

Command-line alternative:

```bash
mysql -u root -p --table -vvv < Unit_3/Unit_3_Q3_1.sql > Unit_3/outputs/Unit_3_Q3_1_output.txt
```

## Notes

- **MySQL 8.0.16+ is required** (CHECK constraints are enforced from this version; `RENAME COLUMN`, expression defaults and CTEs also need 8.0).
- **Expected errors:** statements that are meant to fail (constraint violations, invalid input) are run through a helper procedure `try_run(...)`, so Workbench shows `REJECTED (error NNNN): <message>` instead of stopping the script. Each is labelled with a heading above it.
- **Safe Updates:** scripts that use UPDATE/DELETE set `SQL_SAFE_UPDATES = 0` for the session, because Workbench's default Safe Updates mode blocks them.
- **Unit 5 Q5.2** creates roles and users (`admin_user`, `inv_manager_user`, `auditor_user`), so run it with an admin account such as `root`. The permitted/denied checks per role are listed at the bottom of the script; run them in separate Workbench connections for each user.
- **Unit 4 Q4.3**: two-connection lock demonstration steps are in the comments (open two query tabs, each is its own connection).
- Replace `<YourName>` and `<RollNo>` in the header of every `.sql` file and in this README before submission.
- Unit 1 Q1.1 and Unit 4 contain the diagrams/FD/schedule analysis as SQL comments alongside runnable code.
