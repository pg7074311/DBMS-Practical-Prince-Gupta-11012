-- ============================================================
-- Name           : <YourName>
-- Roll Number    : <RollNo>
-- Unit Number    : 5
-- Question Number: 5.2
-- Practical Title: Automated Audit Trail Using Triggers
-- Platform       : MySQL 8.0 (MySQL Workbench)
-- Note           : Run as an admin account (e.g. root): it creates roles and users.
-- ============================================================

SET SQL_SAFE_UPDATES = 0;

-- Clean up from earlier runs
DROP DATABASE IF EXISTS inventory;
DROP USER IF EXISTS 'admin_user'@'localhost', 'inv_manager_user'@'localhost', 'auditor_user'@'localhost';
DROP ROLE IF EXISTS 'admin_role', 'inv_manager_role', 'auditor_role';

CREATE DATABASE inventory;
USE inventory;

CREATE TABLE Product (
    product_id INT AUTO_INCREMENT PRIMARY KEY,
    name       VARCHAR(80) NOT NULL,
    price      DECIMAL(10,2) NOT NULL CHECK (price >= 0),
    stock      INT NOT NULL CHECK (stock >= 0)
);
CREATE TABLE Product_Audit (
    audit_id   BIGINT AUTO_INCREMENT PRIMARY KEY,
    product_id INT NOT NULL,
    operation  VARCHAR(10) NOT NULL,
    old_name   VARCHAR(80), new_name  VARCHAR(80),
    old_price  DECIMAL(10,2), new_price DECIMAL(10,2),
    old_stock  INT, new_stock INT,
    changed_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
    changed_by VARCHAR(100) NOT NULL
);

-- ---------------- TRIGGERS ----------------
-- MySQL triggers run with the privileges of their DEFINER, so a user who may only UPDATE
-- Product can still cause audit rows to be written. USER() records the real caller.
DELIMITER $$

CREATE TRIGGER trg_product_after_update
AFTER UPDATE ON Product
FOR EACH ROW
BEGIN
    IF NOT (NEW.price <=> OLD.price) OR NOT (NEW.stock <=> OLD.stock) THEN
        INSERT INTO Product_Audit(product_id, operation, old_name, new_name,
                                  old_price, new_price, old_stock, new_stock, changed_by)
        VALUES (OLD.product_id, 'UPDATE', OLD.name, NEW.name,
                OLD.price, NEW.price, OLD.stock, NEW.stock, USER());
    END IF;
END$$

CREATE TRIGGER trg_product_after_delete
AFTER DELETE ON Product
FOR EACH ROW
BEGIN
    INSERT INTO Product_Audit(product_id, operation, old_name, old_price, old_stock, changed_by)
    VALUES (OLD.product_id, 'DELETE', OLD.name, OLD.price, OLD.stock, USER());
END$$

DELIMITER ;

INSERT INTO Product(name,price,stock) VALUES
 ('Laptop',55000,10),('Phone',20000,25),('Headphones',3000,60);

-- ---------------- ROLES & USERS (least privilege) ----------------
CREATE ROLE 'admin_role', 'inv_manager_role', 'auditor_role';

-- Administrator: everything in the inventory database
GRANT ALL PRIVILEGES ON inventory.* TO 'admin_role';

-- Inventory manager: read products, add products, update ONLY price & stock.
-- No DELETE on Product and no access to the audit table.
GRANT SELECT, INSERT ON inventory.Product TO 'inv_manager_role';
GRANT UPDATE (price, stock) ON inventory.Product TO 'inv_manager_role';

-- Read-only auditor: SELECT on both tables
GRANT SELECT ON inventory.Product       TO 'auditor_role';
GRANT SELECT ON inventory.Product_Audit TO 'auditor_role';

CREATE USER 'admin_user'@'localhost'       IDENTIFIED BY 'Admin@123';
CREATE USER 'inv_manager_user'@'localhost' IDENTIFIED BY 'Manager@123';
CREATE USER 'auditor_user'@'localhost'     IDENTIFIED BY 'Auditor@123';

GRANT 'admin_role'       TO 'admin_user'@'localhost';
GRANT 'inv_manager_role' TO 'inv_manager_user'@'localhost';
GRANT 'auditor_role'     TO 'auditor_user'@'localhost';
SET DEFAULT ROLE ALL TO 'admin_user'@'localhost', 'inv_manager_user'@'localhost', 'auditor_user'@'localhost';

SELECT '--- Privileges granted to each role ---' AS info;
SHOW GRANTS FOR 'admin_role';
SHOW GRANTS FOR 'inv_manager_role';
SHOW GRANTS FOR 'auditor_role';

-- ---------------- TRIGGER DEMONSTRATION (as the current admin account) ----------------
SELECT '--- Price/stock updates and a delete fire the triggers ---' AS info;
UPDATE Product SET price = 52000 WHERE name = 'Laptop';
UPDATE Product SET stock = stock - 3 WHERE name = 'Phone';
UPDATE Product SET name = 'Laptop Pro' WHERE product_id = 1;      -- name only: NOT audited
DELETE FROM Product WHERE name = 'Headphones';

SELECT audit_id, product_id, operation, old_price, new_price, old_stock, new_stock, changed_by
FROM Product_Audit ORDER BY audit_id;       -- expect 3 rows (the name-only update is ignored)

/* ------------------------------------------------------------
   PERMITTED / DENIED OPERATIONS PER ROLE
   Workbench uses one login per connection, so create three new connections
   (Home -> "+" next to MySQL Connections) for these accounts on localhost:
       admin_user / Admin@123    inv_manager_user / Manager@123    auditor_user / Auditor@123
   Then run in each connection:

   -- inv_manager_user
   UPDATE inventory.Product SET price = 51000 WHERE name = 'Laptop Pro';   -- PERMITTED (audited)
   UPDATE inventory.Product SET stock = stock - 1 WHERE name = 'Phone';    -- PERMITTED (audited)
   DELETE FROM inventory.Product WHERE product_id = 2;                     -- DENIED
   UPDATE inventory.Product SET name = 'Hacked' WHERE product_id = 1;      -- DENIED (column not granted)
   SELECT * FROM inventory.Product_Audit;                                  -- DENIED

   -- auditor_user
   SELECT COUNT(*) FROM inventory.Product;                                 -- PERMITTED
   SELECT * FROM inventory.Product_Audit;                                  -- PERMITTED (shows changed_by)
   UPDATE inventory.Product SET price = 1 WHERE product_id = 1;            -- DENIED
   DELETE FROM inventory.Product_Audit;                                    -- DENIED (log cannot be tampered)

   -- admin_user
   DELETE FROM inventory.Product WHERE product_id = 2;                     -- PERMITTED (audited as DELETE)
   ------------------------------------------------------------ */
