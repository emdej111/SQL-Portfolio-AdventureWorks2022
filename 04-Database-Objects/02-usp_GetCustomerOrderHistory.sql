/*
===============================================================================
FILE NAME:    02-usp_GetCustomerOrderHistory.sql
PROJECT:      AdventureWorks CRM Tooling
AUTHOR:       emdej111 - Monika Jurak
DATE:         24-01-2026
DESCRIPTION:  Parameterized stored procedure for dynamic customer order lookups.
===============================================================================
1. GOAL:       Fetch all orders for a specific customer using an Input Parameter.
2. TABLES:     Sales.SalesOrderHeader, Sales.SalesOrderDetail.
3. LOGIC:      - Define a procedure that accepts @CustomerID (INT).
               - Use the parameter in the WHERE clause.
               - This ensures reusability and protects against SQL Injection.
===============================================================================
*/

-- STEP 1: Explore the tables
SELECT * FROM Sales.SalesOrderHeader;
SELECT * FROM Sales.SalesOrderDetail;

-- STEP 2: Test the query for one customer, before putting it into a procedure
SELECT * FROM Sales.SalesOrderHeader WHERE CustomerID = 29844;

-- STEP 3: Remove the old version of the procedure, if it exists
DROP PROCEDURE IF EXISTS dbo.usp_GetCustomerOrderHistory;
GO

-- STEP 4: Create the procedure
CREATE PROCEDURE dbo.usp_GetCustomerOrderHistory
    @CustomerID INT -- input parameter, the value is given when the procedure is executed
AS
SELECT soh.SalesOrderID,
       CONVERT(varchar(10), soh.OrderDate, 104) AS OrderDate, -- 104 = dd.MM.yyyy; CONVERT is used because FORMAT is much slower (it runs through the .NET CLR)
       COUNT(sod.SalesOrderDetailID) AS NumberOfItems, -- order lines
       SUM(sod.OrderQty) AS TotalQuantity, -- pieces
       ROUND(soh.TotalDue, 2) AS TotalDue
FROM Sales.SalesOrderHeader soh
JOIN Sales.SalesOrderDetail sod 
    ON soh.SalesOrderID = sod.SalesOrderID
WHERE soh.CustomerID = @CustomerID
GROUP BY soh.SalesOrderID, soh.OrderDate, soh.TotalDue
ORDER BY soh.OrderDate DESC; -- newest order first
GO

----------------- FINAL BUSINESS REPORT -----------------
-- STEP 5: Run the same procedure for different customers
EXEC dbo.usp_GetCustomerOrderHistory @CustomerID = 29844;
EXEC dbo.usp_GetCustomerOrderHistory @CustomerID = 11000;

-- A customer that does not exist returns 0 rows, not an error
EXEC dbo.usp_GetCustomerOrderHistory @CustomerID = 0;

/* LOGIC EXPLANATION:
   1. STORED PROCEDURE: 
      A procedure is a saved script with a name. We write the query once and 
      run it with EXEC as many times as we need.

   2. INPUT PARAMETER: 
      '@CustomerID INT' works like an empty field that is filled in when the 
      procedure is executed. Only the value changes, the query stays the same.

   3. SQL INJECTION: 
      The parameter is always treated as a value, never as a part of the SQL 
      code. It is also an INT, so text like '1; DROP TABLE' is rejected.

   4. JOIN AND GROUP BY: 
      One order has many rows in 'SalesOrderDetail'. Grouping by order returns 
      one row per order. TotalDue is in GROUP BY and not in SUM(), because the 
      JOIN repeats it for every item and SUM() would count it many times.

   5. VIEW vs. PROCEDURE: 
      A view cannot take a parameter, but a procedure can. On the other hand, 
      a view can be used in FROM and joined, and a procedure cannot.
*/
