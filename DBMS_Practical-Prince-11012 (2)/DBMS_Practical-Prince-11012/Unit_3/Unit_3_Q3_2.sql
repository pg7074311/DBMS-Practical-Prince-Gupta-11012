-- ============================================================
-- Name           : <YourName>
-- Roll Number    : <RollNo>
-- Unit Number    : 3
-- Question Number: 3.2
-- Practical Title: Retail Analytics Using Joins, Subqueries & Aggregates
-- Platform       : MySQL 8.0 (MySQL Workbench)
-- ============================================================

DROP DATABASE IF EXISTS retail;
CREATE DATABASE retail;
USE retail;

CREATE TABLE Customer (
    customer_id INT AUTO_INCREMENT PRIMARY KEY,
    name        VARCHAR(80) NOT NULL,
    city        VARCHAR(50)
);
CREATE TABLE Product (
    product_id INT AUTO_INCREMENT PRIMARY KEY,
    name       VARCHAR(80) NOT NULL,
    category   VARCHAR(40) NOT NULL,
    price      DECIMAL(10,2) NOT NULL CHECK (price > 0)
);
CREATE TABLE Orders (
    order_id    INT AUTO_INCREMENT PRIMARY KEY,
    customer_id INT NOT NULL,
    order_date  DATE NOT NULL,
    FOREIGN KEY (customer_id) REFERENCES Customer(customer_id)
);
CREATE TABLE Order_Item (
    order_id   INT NOT NULL,
    product_id INT NOT NULL,
    quantity   INT NOT NULL CHECK (quantity > 0),
    PRIMARY KEY (order_id, product_id),
    FOREIGN KEY (order_id)   REFERENCES Orders(order_id),
    FOREIGN KEY (product_id) REFERENCES Product(product_id)
);

INSERT INTO Customer(name,city) VALUES
 ('Asha','Delhi'),('Rohan','Mumbai'),('Neha','Pune'),('Vikram','Delhi'),('Sara','Chennai');
INSERT INTO Product(name,category,price) VALUES
 ('Laptop','Electronics',55000),('Phone','Electronics',20000),('Headphones','Electronics',3000),
 ('Desk','Furniture',7000),('Chair','Furniture',4500),('Notebook','Stationery',60),
 ('Pen Set','Stationery',150),('Lamp','Furniture',1200);       -- Lamp & Pen Set are never ordered below
INSERT INTO Orders(customer_id,order_date) VALUES
 (1,'2026-10-05'),(1,'2026-11-12'),(2,'2026-10-20'),(3,'2026-11-03'),
 (3,'2026-12-01'),(4,'2026-12-10'),(2,'2026-12-15');
INSERT INTO Order_Item VALUES
 (1,1,1),(1,3,2),(2,6,10),(3,2,1),(3,5,2),(4,4,1),(4,6,5),(5,2,2),(6,5,1),(7,1,1),(7,3,1);

-- Q1: Customer-wise order totals (LEFT JOIN keeps customers with no orders)
SELECT '--- Q1: customer-wise order totals ---' AS info;
SELECT c.name, COUNT(DISTINCT o.order_id) AS orders,
       COALESCE(SUM(oi.quantity*p.price),0) AS total_spent
FROM Customer c
LEFT JOIN Orders o      ON o.customer_id = c.customer_id
LEFT JOIN Order_Item oi ON oi.order_id   = o.order_id
LEFT JOIN Product p     ON p.product_id  = oi.product_id
GROUP BY c.name ORDER BY total_spent DESC;

-- Q2: Products never ordered (non-correlated subquery)
SELECT '--- Q2: products never ordered ---' AS info;
SELECT product_id, name FROM Product
WHERE product_id NOT IN (SELECT DISTINCT product_id FROM Order_Item);

-- Q3: Highest-value order
SELECT '--- Q3: highest-value order ---' AS info;
SELECT o.order_id, c.name, SUM(oi.quantity*p.price) AS order_value
FROM Orders o
JOIN Customer c    ON c.customer_id = o.customer_id
JOIN Order_Item oi ON oi.order_id   = o.order_id
JOIN Product p     ON p.product_id  = oi.product_id
GROUP BY o.order_id, c.name
ORDER BY order_value DESC LIMIT 1;

-- Q4: Monthly revenue
SELECT '--- Q4: monthly revenue ---' AS info;
SELECT DATE_FORMAT(o.order_date,'%Y-%m') AS month, SUM(oi.quantity*p.price) AS revenue
FROM Orders o
JOIN Order_Item oi ON oi.order_id  = o.order_id
JOIN Product p     ON p.product_id = oi.product_id
GROUP BY DATE_FORMAT(o.order_date,'%Y-%m') ORDER BY month;

-- Q5: Category-wise sales with HAVING
SELECT '--- Q5: category-wise sales (> 5000) ---' AS info;
SELECT p.category, SUM(oi.quantity) AS units, SUM(oi.quantity*p.price) AS sales
FROM Order_Item oi JOIN Product p ON p.product_id = oi.product_id
GROUP BY p.category HAVING SUM(oi.quantity*p.price) > 5000 ORDER BY sales DESC;

-- Q6: Customers spending above average (non-correlated subquery on an aggregate)
SELECT '--- Q6: customers spending above the average customer ---' AS info;
WITH totals AS (
    SELECT o.customer_id, SUM(oi.quantity*p.price) AS spent
    FROM Orders o
    JOIN Order_Item oi ON oi.order_id  = o.order_id
    JOIN Product p     ON p.product_id = oi.product_id
    GROUP BY o.customer_id)
SELECT c.name, t.spent
FROM totals t JOIN Customer c ON c.customer_id = t.customer_id
WHERE t.spent > (SELECT AVG(spent) FROM totals) ORDER BY t.spent DESC;

-- Q7: Correlated subquery - products priced above the average of their own category
SELECT '--- Q7: products above their category average (correlated) ---' AS info;
SELECT p.name, p.category, p.price FROM Product p
WHERE p.price > (SELECT AVG(p2.price) FROM Product p2 WHERE p2.category = p.category)
ORDER BY p.category, p.price DESC;

-- Q8: Customers who never ordered (LEFT JOIN anti-join)
SELECT '--- Q8: customers with no orders ---' AS info;
SELECT c.name FROM Customer c LEFT JOIN Orders o ON o.customer_id = c.customer_id
WHERE o.order_id IS NULL;
