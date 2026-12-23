-- ============================================================
-- Name           : <YourName>
-- Roll Number    : <RollNo>
-- Unit Number    : 4
-- Question Number: 4.2
-- Practical Title: Normalization Case Study: 1NF to BCNF
-- Platform       : MySQL 8.0 (MySQL Workbench)
-- ============================================================

DROP DATABASE IF EXISTS norm;
CREATE DATABASE norm;
USE norm;
SET SQL_SAFE_UPDATES = 0;

/* ------------------------------------------------------------
   UNNORMALIZED TABLE
   ORDER_DATA(Order_ID, Order_Date, Customer_ID, Customer_Name, Customer_City,
              Product_ID, Product_Name, Unit_Price, Quantity)

   FUNCTIONAL DEPENDENCIES
     FD1: Order_ID                -> Order_Date, Customer_ID
     FD2: Customer_ID             -> Customer_Name, Customer_City
     FD3: Product_ID              -> Product_Name, Unit_Price
     FD4: Order_ID, Product_ID    -> Quantity
   CANDIDATE KEY: {Order_ID, Product_ID}
     closure = {Order_ID,Product_ID} -> Order_Date,Customer_ID (FD1)
               -> Customer_Name,Customer_City (FD2) -> Product_Name,Unit_Price (FD3)
               -> Quantity (FD4)  = all attributes. No proper subset is a key.

   ANOMALIES
     Insertion: cannot add a new product/customer until an order exists.
     Deletion : deleting the only order of a product loses the product's name/price.
     Update   : changing a customer's city must be done in every row; missing one
                leaves inconsistent data.

   1NF  : atomic values, a key defined (the raw table below satisfies it).
   2NF  : remove partial dependencies on part of the key
          (Order_ID -> ..., Product_ID -> ... violate 2NF).
   3NF  : remove transitive dependency Order_ID -> Customer_ID -> Customer_Name/City.
   BCNF : every determinant is a candidate key in the final relations -> satisfied.
   ------------------------------------------------------------ */

-- STEP 0 / 1NF: single table with composite key
CREATE TABLE Order_Data_1NF (
    order_id      INT,
    order_date    DATE,
    customer_id   INT,
    customer_name VARCHAR(80),
    customer_city VARCHAR(50),
    product_id    INT,
    product_name  VARCHAR(80),
    unit_price    DECIMAL(10,2),
    quantity      INT,
    PRIMARY KEY (order_id, product_id)
);
INSERT INTO Order_Data_1NF VALUES
 (1,'2026-11-01',101,'Asha','Delhi',  501,'Laptop',55000,1),
 (1,'2026-11-01',101,'Asha','Delhi',  502,'Mouse',  800,2),
 (2,'2026-11-05',102,'Rohan','Mumbai',501,'Laptop',55000,1),
 (3,'2026-11-09',101,'Asha','Delhi',  503,'Keyboard',1500,1);

-- 2NF: split partial dependencies
CREATE TABLE Order_Header_2NF (order_id INT PRIMARY KEY, order_date DATE,
    customer_id INT, customer_name VARCHAR(80), customer_city VARCHAR(50));
CREATE TABLE Product_2NF (product_id INT PRIMARY KEY, product_name VARCHAR(80), unit_price DECIMAL(10,2));
CREATE TABLE Order_Line_2NF (order_id INT, product_id INT, quantity INT, PRIMARY KEY(order_id,product_id));

INSERT INTO Order_Header_2NF SELECT DISTINCT order_id,order_date,customer_id,customer_name,customer_city FROM Order_Data_1NF;
INSERT INTO Product_2NF      SELECT DISTINCT product_id,product_name,unit_price FROM Order_Data_1NF;
INSERT INTO Order_Line_2NF   SELECT order_id,product_id,quantity FROM Order_Data_1NF;

-- 3NF (also BCNF): remove transitive dependency, add keys
CREATE TABLE Customer (
    customer_id   INT PRIMARY KEY,
    customer_name VARCHAR(80) NOT NULL,
    customer_city VARCHAR(50)
);
CREATE TABLE Product (
    product_id   INT PRIMARY KEY,
    product_name VARCHAR(80) NOT NULL,
    unit_price   DECIMAL(10,2) NOT NULL CHECK (unit_price > 0)
);
CREATE TABLE Orders (
    order_id    INT PRIMARY KEY,
    order_date  DATE NOT NULL,
    customer_id INT NOT NULL,
    FOREIGN KEY (customer_id) REFERENCES Customer(customer_id)
);
CREATE TABLE Order_Item (
    order_id   INT,
    product_id INT,
    quantity   INT NOT NULL CHECK (quantity > 0),
    PRIMARY KEY (order_id, product_id),
    FOREIGN KEY (order_id)   REFERENCES Orders(order_id),
    FOREIGN KEY (product_id) REFERENCES Product(product_id)
);

INSERT INTO Customer SELECT DISTINCT customer_id,customer_name,customer_city FROM Order_Header_2NF;
INSERT INTO Product  SELECT * FROM Product_2NF;
INSERT INTO Orders   SELECT order_id,order_date,customer_id FROM Order_Header_2NF;
INSERT INTO Order_Item SELECT * FROM Order_Line_2NF;

/* BCNF check (determinant -> must be a candidate key):
     Customer  : customer_id -> ...                 (key)        OK
     Product   : product_id -> ...                  (key)        OK
     Orders    : order_id -> order_date,customer_id (key)        OK
     Order_Item: (order_id,product_id) -> quantity  (key)        OK
   All relations are in BCNF; no further decomposition is required.

   LOSSLESS JOIN: each split shares a common attribute that is a key of one side
   (customer_id, product_id, order_id), so joining the pieces reproduces the
   original table exactly - verified below.
   DEPENDENCY PRESERVATION: FD1..FD4 each lie entirely inside one final relation,
   so all can be enforced without joins. */

-- The rejoin of the 4 final tables (used by both checks below)
CREATE VIEW Rejoined AS
SELECT o.order_id, o.order_date, c.customer_id, c.customer_name, c.customer_city,
       p.product_id, p.product_name, p.unit_price, oi.quantity
FROM Orders o
JOIN Customer c    ON c.customer_id = o.customer_id
JOIN Order_Item oi ON oi.order_id   = o.order_id
JOIN Product p     ON p.product_id  = oi.product_id;

SELECT '--- Lossless-join check: rows in original but not in rejoin (expect 0) ---' AS info;
SELECT COUNT(*) AS lost_rows FROM Order_Data_1NF d
WHERE NOT EXISTS (SELECT 1 FROM Rejoined r
                  WHERE r.order_id = d.order_id AND r.product_id = d.product_id
                    AND r.order_date = d.order_date AND r.customer_id = d.customer_id
                    AND r.customer_name = d.customer_name AND r.customer_city = d.customer_city
                    AND r.product_name = d.product_name AND r.unit_price = d.unit_price
                    AND r.quantity = d.quantity);

SELECT '--- Spurious rows in rejoin (expect 0) ---' AS info;
SELECT COUNT(*) AS spurious_rows FROM Rejoined r
WHERE NOT EXISTS (SELECT 1 FROM Order_Data_1NF d
                  WHERE r.order_id = d.order_id AND r.product_id = d.product_id
                    AND r.order_date = d.order_date AND r.customer_id = d.customer_id
                    AND r.customer_name = d.customer_name AND r.customer_city = d.customer_city
                    AND r.product_name = d.product_name AND r.unit_price = d.unit_price
                    AND r.quantity = d.quantity);

-- Anomalies fixed
SELECT '--- Insertion anomaly fixed: add product with no order ---' AS info;
INSERT INTO Product VALUES (504,'Monitor',12000);
SELECT '--- Update anomaly fixed: one-row city update ---' AS info;
UPDATE Customer SET customer_city = 'Gurgaon' WHERE customer_id = 101;
SELECT * FROM Customer ORDER BY customer_id;
SELECT '--- Deletion anomaly fixed: deleting an order keeps the product ---' AS info;
DELETE FROM Order_Item WHERE order_id = 2;
DELETE FROM Orders WHERE order_id = 2;
SELECT * FROM Product ORDER BY product_id;
