/*
===============================================================================
SQL BOOTCAMP: 04-DATABASE OBJECTS (30 CHALLENGES)
PROJECT:       AdventureWorks Mastery Lab
AUTHOR:        emdej111 - Monika Jurak
DATE:          07-01-2026
DESCRIPTION:   Creating and managing Views, Stored Procedures, and Functions.
INSTRUCTIONS:  Solve each task below the comment. Use CREATE/ALTER/DROP statements.
===============================================================================
*/

-- ============================================================================
-- LEVEL 9: VIEWS (10 TASKS) - "Virtual Tables"
-- ============================================================================

-- 01. Create a View named 'vw_ProductFullInfo' that joins Product, Subcategory, and Category.
SELECT * FROM Production.Product;
SELECT * FROM Production.ProductSubcategory;
SELECT * FROM Production.ProductCategory;

DROP VIEW IF EXISTS dbo.vw_ProductFullInfo;
GO
CREATE VIEW dbo.vw_ProductFullInfo AS
SELECT p.ProductID,
       p.Name AS ProductName,
       p.Color,
       p.ListPrice,
       ps.Name AS SubcategoryName,
       pc.Name AS CategoryName
FROM Production.Product p
LEFT JOIN Production.ProductSubcategory ps -- LEFT JOIN keeps products without a subcategory
    ON p.ProductSubcategoryID = ps.ProductSubcategoryID
LEFT JOIN Production.ProductCategory pc 
    ON ps.ProductCategoryID = pc.ProductCategoryID;
GO
SELECT * FROM dbo.vw_ProductFullInfo;

-- 02. Create a View 'vw_ActiveEmployees' that only shows employees where CurrentFlag = 1.
SELECT * FROM HumanResources.Employee;

DROP VIEW IF EXISTS dbo.vw_ActiveEmployees;
GO
CREATE VIEW dbo.vw_ActiveEmployees AS
SELECT BusinessEntityID,
       JobTitle,
       HireDate
FROM HumanResources.Employee
WHERE CurrentFlag = 1;
GO
SELECT * FROM dbo.vw_ActiveEmployees;

-- 03. Create a View that displays total sales (TotalDue) per Year and Month.
SELECT * FROM Sales.SalesOrderHeader;

DROP VIEW IF EXISTS dbo.vw_MonthlySales;
GO
CREATE VIEW dbo.vw_MonthlySales AS
SELECT YEAR(OrderDate) AS SalesYear,
       MONTH(OrderDate) AS SalesMonth,
       SUM(TotalDue) AS TotalSales
FROM Sales.SalesOrderHeader
GROUP BY YEAR(OrderDate), MONTH(OrderDate);
GO
SELECT * FROM dbo.vw_MonthlySales
ORDER BY SalesYear, SalesMonth;

-- 04. Create a View 'vw_CustomerContactList' showing CustomerID, FullName (from Person), and Email.
SELECT * FROM Sales.Customer;
SELECT * FROM Person.Person;
SELECT * FROM Person.EmailAddress;

DROP VIEW IF EXISTS dbo.vw_CustomerContactList;
GO
CREATE VIEW dbo.vw_CustomerContactList AS
SELECT c.CustomerID,
       CONCAT(p.FirstName, ' ', p.LastName) AS FullName,
       ea.EmailAddress
FROM Sales.Customer c
JOIN Person.Person p 
    ON c.PersonID = p.BusinessEntityID -- PersonID is the link to Person, not CustomerID
JOIN Person.EmailAddress ea 
    ON p.BusinessEntityID = ea.BusinessEntityID;
GO
SELECT * FROM dbo.vw_CustomerContactList;
-- Customers without a PersonID (stores without a contact person) are not in the list

-- 05. Create a View that calculates the current stock level for each product across all locations.
SELECT * FROM Production.ProductInventory;
SELECT * FROM Production.Product;

DROP VIEW IF EXISTS dbo.vw_ProductStockLevel;
GO
CREATE VIEW dbo.vw_ProductStockLevel AS
SELECT p.ProductID,
       p.Name AS ProductName,
       ISNULL(SUM(pi.Quantity), 0) AS TotalStock -- products without inventory records get 0
FROM Production.Product p
LEFT JOIN Production.ProductInventory pi 
    ON p.ProductID = pi.ProductID
GROUP BY p.ProductID, p.Name;
GO
SELECT * FROM dbo.vw_ProductStockLevel;

-- 06. Update an existing View using the 'ALTER VIEW' command to add a new column.
-- I change the view from task 05 and add the number of locations
GO
ALTER VIEW dbo.vw_ProductStockLevel AS
SELECT p.ProductID,
       p.Name AS ProductName,
       ISNULL(SUM(pi.Quantity), 0) AS TotalStock,
       COUNT(pi.LocationID) AS NumberOfLocations -- new column
FROM Production.Product p
LEFT JOIN Production.ProductInventory pi 
    ON p.ProductID = pi.ProductID
GROUP BY p.ProductID, p.Name;
GO
SELECT * FROM dbo.vw_ProductStockLevel;
/* ALTER VIEW replaces the whole definition, so the complete SELECT must be written again.
   Compared to DROP + CREATE, ALTER keeps the permissions that users already have on the view. */

-- 07. Create a View that hides sensitive employee data (like BirthDate) but shows JobTitle and HireDate.
SELECT * FROM HumanResources.Employee;

DROP VIEW IF EXISTS dbo.vw_EmployeePublicInfo;
GO
CREATE VIEW dbo.vw_EmployeePublicInfo AS
SELECT BusinessEntityID,
       JobTitle,
       HireDate
FROM HumanResources.Employee; -- BirthDate, NationalIDNumber, Gender and MaritalStatus are left out
GO
SELECT * FROM dbo.vw_EmployeePublicInfo;

-- 08. Use 'DROP VIEW' to remove a temporary test view you created.
DROP VIEW IF EXISTS dbo.vw_TestView;
GO
CREATE VIEW dbo.vw_TestView AS
SELECT Name FROM Production.ProductCategory;
GO
SELECT * FROM dbo.vw_TestView;

DROP VIEW dbo.vw_TestView; -- removes only the view, the data in ProductCategory is not touched

-- 09. Create a View with the 'SCHEMABINDING' option and research why it is used.
SELECT * FROM Production.Product;

DROP VIEW IF EXISTS dbo.vw_ProductSchemaBound;
GO
CREATE VIEW dbo.vw_ProductSchemaBound 
WITH SCHEMABINDING AS
SELECT ProductID,
       Name,
       ListPrice
FROM Production.Product;
GO
SELECT * FROM dbo.vw_ProductSchemaBound;
/* WHY SCHEMABINDING:
     1. It connects the view with the table. Nobody can drop the table, or change or drop 
        a column that the view uses, while the view exists.
     2. Without it, such a change is allowed and the view breaks the next time we use it.
     3. It is required if we want to create an index on a view.
   RULES: SELECT * is not allowed, and tables must be written with the schema (Production.Product). */

-- 10. Query one of your created Views and apply a WHERE filter on it like a regular table.
SELECT ProductName, 
       SubcategoryName, 
       ListPrice
FROM dbo.vw_ProductFullInfo
WHERE CategoryName = 'Bikes' 
  AND ListPrice > 2000
ORDER BY ListPrice DESC;

-- ============================================================================
-- LEVEL 10: STORED PROCEDURES (10 TASKS) - "Automated Scripts"
-- ============================================================================

-- PREPARATION: Task 13 changes prices, so I work on a copy and not on the original Production.Product
DROP TABLE IF EXISTS dbo.LabProduct;
SELECT * INTO dbo.LabProduct FROM Production.Product; -- SELECT INTO creates a new table and copies the rows

-- 11. Create a Procedure 'usp_GetProductsByColor' that accepts @Color as a parameter.
SELECT * FROM dbo.LabProduct;

DROP PROCEDURE IF EXISTS dbo.usp_GetProductsByColor;
GO
CREATE PROCEDURE dbo.usp_GetProductsByColor
    @Color NVARCHAR(15)
AS
SELECT ProductID,
       Name,
       Color,
       ListPrice
FROM dbo.LabProduct -- the copy, so the price change from task 13 is visible in task 19
WHERE Color = @Color;
GO
EXEC dbo.usp_GetProductsByColor @Color = 'Red';

-- 12. Write a Procedure that returns all orders placed by a specific CustomerID (passed as @CustID).
SELECT * FROM Sales.SalesOrderHeader;

DROP PROCEDURE IF EXISTS dbo.usp_GetOrdersByCustomer;
GO
CREATE PROCEDURE dbo.usp_GetOrdersByCustomer
    @CustID INT
AS
SELECT SalesOrderID,
       CONVERT(varchar(10), OrderDate, 104) AS OrderDate, -- CONVERT is much faster than FORMAT
       TotalDue
FROM Sales.SalesOrderHeader
WHERE CustomerID = @CustID;
GO
EXEC dbo.usp_GetOrdersByCustomer @CustID = 11000;

-- 13. Create a Procedure 'usp_UpdateProductPrice' that updates a product's price based on its ID.
DROP PROCEDURE IF EXISTS dbo.usp_UpdateProductPrice;
GO
CREATE PROCEDURE dbo.usp_UpdateProductPrice
    @ProductID INT,
    @NewPrice MONEY
AS
UPDATE dbo.LabProduct
SET ListPrice = @NewPrice
WHERE ProductID = @ProductID; -- without WHERE every product would get the new price
GO
SELECT ProductID, Name, ListPrice FROM dbo.LabProduct WHERE ProductID = 707; -- before
EXEC dbo.usp_UpdateProductPrice @ProductID = 707, @NewPrice = 39.99;
SELECT ProductID, Name, ListPrice FROM dbo.LabProduct WHERE ProductID = 707; -- after

-- 14. Write a Procedure that returns the total revenue for a specific year.
SELECT * FROM Sales.SalesOrderHeader;

DROP PROCEDURE IF EXISTS dbo.usp_GetRevenueByYear;
GO
CREATE PROCEDURE dbo.usp_GetRevenueByYear
    @Year INT
AS
SELECT SUM(TotalDue) AS TotalRevenue
FROM Sales.SalesOrderHeader
WHERE YEAR(OrderDate) = @Year;
GO
EXEC dbo.usp_GetRevenueByYear @Year = 2013;

-- 15. Create a Procedure with an OUTPUT parameter that returns the total count of active employees.
SELECT * FROM HumanResources.Employee;

DROP PROCEDURE IF EXISTS dbo.usp_GetActiveEmployeeCount;
GO
CREATE PROCEDURE dbo.usp_GetActiveEmployeeCount
    @EmployeeCount INT OUTPUT
AS
SELECT @EmployeeCount = COUNT(*) -- saves the result into the parameter, nothing is displayed
FROM HumanResources.Employee
WHERE CurrentFlag = 1;
GO
DECLARE @Result INT; -- a variable that receives the value from the procedure
EXEC dbo.usp_GetActiveEmployeeCount @EmployeeCount = @Result OUTPUT;
SELECT @Result AS ActiveEmployees;
/* An input parameter sends a value INTO the procedure, an OUTPUT parameter sends a value BACK.
   The word OUTPUT must be written in both places: in the procedure and in the EXEC. */

-- 16. Write a Procedure 'usp_SearchEmployees' that uses the LIKE operator with a @SearchTerm parameter.
SELECT * FROM HumanResources.Employee;
SELECT * FROM Person.Person;

DROP PROCEDURE IF EXISTS dbo.usp_SearchEmployees;
GO
CREATE PROCEDURE dbo.usp_SearchEmployees
    @SearchTerm NVARCHAR(50)
AS
SELECT p.FirstName,
       p.LastName,
       e.JobTitle
FROM HumanResources.Employee e
JOIN Person.Person p 
    ON e.BusinessEntityID = p.BusinessEntityID
WHERE p.LastName LIKE '%' + @SearchTerm + '%'
   OR e.JobTitle LIKE '%' + @SearchTerm + '%';
GO
EXEC dbo.usp_SearchEmployees @SearchTerm = 'Engineer';

-- 17. Create a Procedure that inserts a new record into a (dummy) logging table.
DROP TABLE IF EXISTS dbo.DemoLog;
CREATE TABLE dbo.DemoLog (
    LogID INT IDENTITY(1,1) PRIMARY KEY, -- IDENTITY gives the numbers 1, 2, 3... automatically
    LogMessage NVARCHAR(200) NOT NULL,
    LogDate DATETIME DEFAULT GETDATE() -- filled in automatically if we do not send a value
);

DROP PROCEDURE IF EXISTS dbo.usp_AddLogEntry;
GO
CREATE PROCEDURE dbo.usp_AddLogEntry
    @Message NVARCHAR(200)
AS
INSERT INTO dbo.DemoLog (LogMessage)
VALUES (@Message);
GO
EXEC dbo.usp_AddLogEntry @Message = 'Price list was updated';
SELECT * FROM dbo.DemoLog;

-- 18. Write a Procedure that returns products with stock levels below a given @Threshold.
SELECT * FROM Production.ProductInventory;

DROP PROCEDURE IF EXISTS dbo.usp_GetLowStockProducts;
GO
CREATE PROCEDURE dbo.usp_GetLowStockProducts
    @Threshold INT
AS
SELECT ProductID,
       SUM(Quantity) AS TotalStock
FROM Production.ProductInventory
GROUP BY ProductID
HAVING SUM(Quantity) < @Threshold -- HAVING, because we filter the sum and not single rows
ORDER BY TotalStock;
GO
EXEC dbo.usp_GetLowStockProducts @Threshold = 50;

-- 19. Create a Procedure that executes another procedure inside it (Nested Procedures).
-- I use the procedures from tasks 13 and 11
DROP PROCEDURE IF EXISTS dbo.usp_UpdatePriceAndShowColor;
GO
CREATE PROCEDURE dbo.usp_UpdatePriceAndShowColor
    @ProductID INT,
    @NewPrice MONEY,
    @Color NVARCHAR(15)
AS
EXEC dbo.usp_UpdateProductPrice @ProductID = @ProductID, @NewPrice = @NewPrice;
EXEC dbo.usp_GetProductsByColor @Color = @Color;
GO
EXEC dbo.usp_UpdatePriceAndShowColor @ProductID = 707, @NewPrice = 44.99, @Color = 'Red';
/* In '@ProductID = @ProductID' the left side is the parameter of the inner procedure, 
   and the right side is the value that the outer procedure received. */

-- 20. Use 'EXEC' to run your procedures with different parameter values.
EXEC dbo.usp_GetProductsByColor @Color = 'Black';
EXEC dbo.usp_GetProductsByColor @Color = 'Silver';
EXEC dbo.usp_GetRevenueByYear @Year = 2011;
EXEC dbo.usp_GetRevenueByYear @Year = 2012;
EXEC dbo.usp_SearchEmployees @SearchTerm = 'Manager';
EXEC dbo.usp_GetLowStockProducts @Threshold = 100;

-- ============================================================================
-- LEVEL 11: USER DEFINED FUNCTIONS - UDFs (10 TASKS) - "Custom Logic"
-- ============================================================================

-- 21. Create a Scalar Function 'fn_CalculateTax' that takes a value and returns 10% tax.
DROP FUNCTION IF EXISTS dbo.fn_CalculateTax;
GO
CREATE FUNCTION dbo.fn_CalculateTax (@Amount MONEY)
RETURNS MONEY
AS
BEGIN
    RETURN @Amount * 0.10; -- only the tax, not the price with tax
END;
GO
SELECT Name, 
       ListPrice, 
       dbo.fn_CalculateTax(ListPrice) AS TaxAmount
FROM Production.Product
WHERE ListPrice > 0;

-- 22. Write a Function that takes a BirthDate and returns the current Age in years.
SELECT * FROM HumanResources.Employee;

DROP FUNCTION IF EXISTS dbo.fn_GetAge;
GO
CREATE FUNCTION dbo.fn_GetAge (@BirthDate DATE)
RETURNS INT
AS
BEGIN
    RETURN DATEDIFF(YEAR, @BirthDate, GETDATE()) 
           - CASE 
                 WHEN DATEADD(YEAR, DATEDIFF(YEAR, @BirthDate, GETDATE()), @BirthDate) > GETDATE() THEN 1 
                 ELSE 0 
             END;
END;
GO
SELECT BusinessEntityID, 
       BirthDate, 
       dbo.fn_GetAge(BirthDate) AS Age
FROM HumanResources.Employee;
/* LOGIC EXPLANATION:
   1. DATEDIFF(YEAR) only subtracts the years. A person born in December would be 
      one year too old for almost the whole year.
   2. DATEADD calculates the birthday in the current year. If it is still in the 
      future, CASE takes one year away.
*/

-- 23. Create a Function 'fn_FormatDateEU' that converts a datetime to 'dd-MM-yyyy' string.
SELECT * FROM Sales.SalesOrderHeader;

DROP FUNCTION IF EXISTS dbo.fn_FormatDateEU;
GO
CREATE FUNCTION dbo.fn_FormatDateEU (@Date DATETIME)
RETURNS VARCHAR(10)
AS
BEGIN
    RETURN CONVERT(varchar(10), @Date, 105); -- 105 = dd-MM-yyyy; CONVERT is much faster than FORMAT
END;
GO
SELECT SalesOrderID, 
       OrderDate, 
       dbo.fn_FormatDateEU(OrderDate) AS OrderDateEU
FROM Sales.SalesOrderHeader;

-- 24. Write a Function that returns the FullName when given FirstName, MiddleName, and LastName.
SELECT * FROM Person.Person;

DROP FUNCTION IF EXISTS dbo.fn_GetFullName;
GO
CREATE FUNCTION dbo.fn_GetFullName (@FirstName NVARCHAR(50), @MiddleName NVARCHAR(50), @LastName NVARCHAR(50))
RETURNS NVARCHAR(152) -- 3 x 50 characters + 2 spaces
AS
BEGIN
    RETURN CONCAT(@FirstName, ' ', COALESCE(@MiddleName + ' ', ''), @LastName); -- no double space if there is no middle name
END;
GO
SELECT dbo.fn_GetFullName(FirstName, MiddleName, LastName) AS FullName
FROM Person.Person;

-- 25. Create a Table-Valued Function (TVF) that returns all products for a specific CategoryID.
SELECT * FROM Production.Product;
SELECT * FROM Production.ProductSubcategory;
SELECT * FROM Production.ProductCategory;

DROP FUNCTION IF EXISTS dbo.fn_GetProductsByCategory;
GO
CREATE FUNCTION dbo.fn_GetProductsByCategory (@CategoryID INT)
RETURNS TABLE -- returns a whole result set, not one value
AS
RETURN (
    SELECT p.ProductID,
           p.Name AS ProductName,
           p.ListPrice
    FROM Production.Product p
    JOIN Production.ProductSubcategory ps 
        ON p.ProductSubcategoryID = ps.ProductSubcategoryID
    WHERE ps.ProductCategoryID = @CategoryID
);
GO
SELECT * FROM dbo.fn_GetProductsByCategory(1); -- used in FROM, like a view with a parameter

-- 26. Write a Function that calculates the total days an employee has been with the company.
SELECT * FROM HumanResources.Employee;

DROP FUNCTION IF EXISTS dbo.fn_GetDaysEmployed;
GO
CREATE FUNCTION dbo.fn_GetDaysEmployed (@HireDate DATE)
RETURNS INT
AS
BEGIN
    RETURN DATEDIFF(DAY, @HireDate, GETDATE());
END;
GO
SELECT BusinessEntityID, 
       HireDate, 
       dbo.fn_GetDaysEmployed(HireDate) AS DaysEmployed
FROM HumanResources.Employee
WHERE CurrentFlag = 1;

-- 27. Create a Function that determines if a product is 'Expensive', 'Mid', or 'Cheap' based on price.
SELECT * FROM Production.Product;

DROP FUNCTION IF EXISTS dbo.fn_GetPriceCategory;
GO
CREATE FUNCTION dbo.fn_GetPriceCategory (@Price MONEY)
RETURNS VARCHAR(10)
AS
BEGIN
    RETURN CASE 
               WHEN @Price > 1000 THEN 'Expensive'
               WHEN @Price >= 100 THEN 'Mid'
               ELSE 'Cheap'
           END;
END;
GO
SELECT Name, 
       ListPrice, 
       dbo.fn_GetPriceCategory(ListPrice) AS PriceCategory
FROM Production.Product
WHERE ListPrice > 0 -- products with price 0 are not for sale
ORDER BY ListPrice DESC;

-- 28. Use one of your Scalar Functions inside a SELECT statement on a large table.
SELECT * FROM Sales.SalesOrderDetail; -- more than 120,000 rows

SELECT SalesOrderID,
       ProductID,
       LineTotal,
       dbo.fn_CalculateTax(LineTotal) AS TaxAmount
FROM Sales.SalesOrderDetail;

-- 29. Create a TVF that returns all orders for a specific territory.
SELECT * FROM Sales.SalesOrderHeader;

DROP FUNCTION IF EXISTS dbo.fn_GetOrdersByTerritory;
GO
CREATE FUNCTION dbo.fn_GetOrdersByTerritory (@TerritoryID INT)
RETURNS TABLE
AS
RETURN (
    SELECT SalesOrderID,
           OrderDate,
           CustomerID,
           TotalDue
    FROM Sales.SalesOrderHeader
    WHERE TerritoryID = @TerritoryID
);
GO
SELECT * FROM dbo.fn_GetOrdersByTerritory(1);

-- 30. Research and write a comment on the performance difference between Scalar and Inline Table-Valued Functions.
/* LOGIC EXPLANATION:
   1. SCALAR FUNCTION: 
      Returns one value and is normally executed once for every row. On a table 
      with 120,000 rows that means 120,000 calls. It also prevents SQL Server 
      from using more processors for the query (no parallel plan).

   2. INLINE TABLE-VALUED FUNCTION: 
      Contains only one SELECT. SQL Server puts that SELECT directly into the 
      main query, like a view with a parameter, and makes one plan for everything.

   3. SQL SERVER 2019 AND NEWER: 
      Simple scalar functions can be put into the main query automatically 
      (Scalar UDF Inlining). It does not work for every function. For example, 
      functions that use GETDATE() are still executed row by row.

   4. CONCLUSION: 
      A scalar function is fine for simple calculations. For big tables or for 
      functions that read data, an inline table-valued function is a safer choice.
*/
