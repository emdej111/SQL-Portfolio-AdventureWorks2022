/*
===============================================================================
SQL BOOTCAMP: 05-PERFORMANCE & OPTIMIZATION (20 CHALLENGES)
PROJECT:       AdventureWorks Mastery Lab
AUTHOR:        emdej111 - Monika Jurak
DATE:          07-01-2026
DESCRIPTION:   Understanding Execution Plans, Indexing, and SARGability.
INSTRUCTIONS:  Solve each task. Use 'Include Actual Execution Plan' (Ctrl+M) in SSMS.
===============================================================================
*/

-- ============================================================================
-- LEVEL 12: EXECUTION PLANS & INDEXING (10 TASKS)
-- ============================================================================

-- PREPARATION: Indexes are created only on copies, the original tables are only read
DROP TABLE IF EXISTS dbo.DemoProduct;
DROP TABLE IF EXISTS dbo.DemoOrderHeader;
DROP TABLE IF EXISTS dbo.DemoOrderDetail;

SELECT * INTO dbo.DemoProduct FROM Production.Product;
SELECT * INTO dbo.DemoOrderHeader FROM Sales.SalesOrderHeader;
SELECT * INTO dbo.DemoOrderDetail FROM Sales.SalesOrderDetail; -- stays without a primary key (needed in task 19)

ALTER TABLE dbo.DemoProduct ADD CONSTRAINT PK_DemoProduct PRIMARY KEY (ProductID);
ALTER TABLE dbo.DemoOrderHeader ADD CONSTRAINT PK_DemoOrderHeader PRIMARY KEY (SalesOrderID);
CREATE NONCLUSTERED INDEX IX_DemoOrderHeader_OrderDate ON dbo.DemoOrderHeader (OrderDate); -- needed in task 11
GO

SET QUOTED_IDENTIFIER ON; -- SSMS has this ON by default, but sqlcmd does not (needed for the index in task 14)
GO
SET STATISTICS IO, TIME ON; -- the measurements for all tasks are in the Messages tab
GO

-- 01. Run a SELECT * on Sales.SalesOrderHeader and look at the Execution Plan. 
--     Identify the "Clustered Index Scan" operator.
SELECT * FROM Sales.SalesOrderHeader;

/* MY MEASUREMENTS - ALL ROWS
   Operator in plan:     Clustered Index Scan
   Logical reads:        686
*/
-- The clustered index IS the table, sorted by SalesOrderID. Without a filter all pages must be read.

-- 02. Run a SELECT on a specific SalesOrderID. Observe how the operator 
--     changes to "Clustered Index Seek".
SELECT * FROM Sales.SalesOrderHeader WHERE SalesOrderID = 43659;

/* MY MEASUREMENTS - ONE ORDER
   Operator in plan:     Clustered Index Seek
   Logical reads:        3
*/
-- SalesOrderID is the key of the clustered index, so SQL Server goes directly to the right page.

-- 03. Compare the "Estimated Cost" of a query before and after adding a WHERE clause on a non-indexed column.
SELECT SalesOrderID, Freight FROM Sales.SalesOrderHeader;

/* MY MEASUREMENTS - NO WHERE
   Operator in plan:     Clustered Index Scan
   Logical reads:        686
   Estimated cost:       0.542338
*/

SELECT SalesOrderID, Freight FROM Sales.SalesOrderHeader WHERE Freight > 500;

/* MY MEASUREMENTS - WHERE ON A NON-INDEXED COLUMN
   Operator in plan:     Clustered Index Scan
   Logical reads:        686
   Estimated cost:       0.542338
*/
/* RESULT: The cost and the reads are the same. There is no index on Freight, so SQL Server reads the 
   whole table in both cases, and the filter only decides which rows are returned. */

-- 04. Find all indexes on the Production.Product table using 'sp_helpindex'.
EXEC sp_helpindex 'Production.Product';
-- Result: 4 indexes. AK_Product_Name on the Name column already exists, so in task 05 I work on a copy.

-- 05. Create a Non-Clustered index on the 'Name' column of Production.Product and measure the speed gain.
SELECT ProductID, Name FROM dbo.DemoProduct WHERE Name = 'Chainring';

/* MY MEASUREMENTS - NO INDEX
   Operator in plan:     Clustered Index Scan
   Logical reads:        15
*/

CREATE NONCLUSTERED INDEX IX_DemoProduct_Name ON dbo.DemoProduct (Name);
GO
SELECT ProductID, Name FROM dbo.DemoProduct WHERE Name = 'Chainring';

/* MY MEASUREMENTS - WITH INDEX
   Operator in plan:     Index Seek
   Logical reads:        2
*/
-- I measure the gain in logical reads, because on 504 rows the time is too short to compare.

-- 06. Identify a "Key Lookup" in an execution plan and research why it happens.
SELECT SalesOrderID, OrderDate, TotalDue 
FROM Sales.SalesOrderHeader 
WHERE CustomerID = 29844;

/* MY MEASUREMENTS - KEY LOOKUP
   Operator in plan:     Index Seek + Key Lookup
   Logical reads:        38
*/
/* WHY IT HAPPENS: The index on CustomerID finds the orders, but it does not contain OrderDate and TotalDue.
   For every order that was found, SQL Server goes back to the table to read them.
   HOW TO REMOVE IT: add the missing columns to the index with INCLUDE (see 02-Index-Impact-Analysis.sql). */

-- 07. Use the 'SET STATISTICS IO ON' command to see how many logical reads your query performs.
SET STATISTICS IO ON; -- already on from the beginning of the script, repeated here because of the task
SELECT ProductID, SUM(OrderQty) AS TotalQuantity
FROM Sales.SalesOrderDetail
GROUP BY ProductID;

/* MY MEASUREMENTS - STATISTICS IO
   Operator in plan:     Clustered Index Scan + Hash Match (Aggregate)
   Logical reads:        1238
*/
-- One logical read = one 8 KB page read from memory. Fewer pages means less work for the same result.

-- 08. Compare the performance of a JOIN vs. a Subquery for the same result set.
-- Products that were sold at least once
SELECT DISTINCT p.ProductID, p.Name
FROM Production.Product p
JOIN Sales.SalesOrderDetail sod 
    ON p.ProductID = sod.ProductID;

/* MY MEASUREMENTS - JOIN + DISTINCT
   Operator in plan:     Merge Join
   Logical reads:        15 (Product), 273 (SalesOrderDetail)
*/

SELECT p.ProductID, p.Name
FROM Production.Product p
WHERE p.ProductID IN (SELECT sod.ProductID FROM Sales.SalesOrderDetail sod);

/* MY MEASUREMENTS - SUBQUERY WITH IN
   Operator in plan:     Merge Join
   Logical reads:        15 (Product), 273 (SalesOrderDetail)
*/
/* RESULT: Both queries have the same plan and the same reads. SQL Server understood that they ask for the 
   same thing. IN is easier to read here, because it does not need DISTINCT. */

-- 09. Research "Index Fragmentation" and find the command to check fragmentation levels for AdventureWorks tables.
SELECT TOP 10 OBJECT_NAME(ips.object_id) AS TableName,
       i.name AS IndexName,
       ROUND(ips.avg_fragmentation_in_percent, 2) AS FragmentationPct,
       ips.page_count AS PageCount
FROM sys.dm_db_index_physical_stats(DB_ID(), NULL, NULL, NULL, 'LIMITED') ips
JOIN sys.indexes i 
    ON ips.object_id = i.object_id 
    AND ips.index_id = i.index_id
WHERE ips.page_count > 100 -- fragmentation of small tables is not important
ORDER BY ips.avg_fragmentation_in_percent DESC;
/* FRAGMENTATION means that the order of the index pages on the disk is not the same as their logical order.
   It is caused by INSERT, UPDATE and DELETE. 
   HOW TO FIX IT (common recommendation):
     5% - 30%:  ALTER INDEX ... REORGANIZE  (light, works while the table is in use)
     over 30%:  ALTER INDEX ... REBUILD     (creates the index again) */

-- 10. Drop a Non-Clustered index you created and observe the performance impact on a search query.
DROP INDEX IX_DemoProduct_Name ON dbo.DemoProduct;
GO
SELECT ProductID, Name FROM dbo.DemoProduct WHERE Name = 'Chainring';

/* MY MEASUREMENTS - AFTER DROP INDEX
   Operator in plan:     Clustered Index Scan
   Logical reads:        15
*/
-- The result is the same as in task 05 before the index: SQL Server must read the whole table again.

-- ============================================================================
-- LEVEL 13: SARGability & QUERY REFACTORING (10 TASKS)
-- ============================================================================

-- 11. REFACTOR: Change a query that uses 'WHERE YEAR(OrderDate) = 2011' 
--     to a SARGable version using 'OrderDate >= ... AND OrderDate < ...'.
-- Before
SELECT SalesOrderID, OrderDate FROM dbo.DemoOrderHeader WHERE YEAR(OrderDate) = 2011;

/* MY MEASUREMENTS - YEAR FUNCTION
   Operator in plan:     Index Scan
   Logical reads:        73
*/

-- After
SELECT SalesOrderID, OrderDate FROM dbo.DemoOrderHeader WHERE OrderDate >= '2011-01-01' AND OrderDate < '2012-01-01';

/* MY MEASUREMENTS - DATE RANGE
   Operator in plan:     Index Seek
   Logical reads:        6
*/
-- YEAR() must be calculated for every row. The date range uses the order of the index.

-- 12. REFACTOR: Avoid using 'LIKE %Term%' (leading wildcard) and compare it with 'LIKE Term%'.
SELECT LastName, FirstName FROM Person.Person WHERE LastName LIKE '%Smi%';

/* MY MEASUREMENTS - LEADING WILDCARD
   Operator in plan:     Index Scan
   Logical reads:        105
*/

SELECT LastName, FirstName FROM Person.Person WHERE LastName LIKE 'Smi%';

/* MY MEASUREMENTS - NO LEADING WILDCARD
   Operator in plan:     Index Seek
   Logical reads:        3
*/
/* An index is like a phone book. We can quickly find names that START with 'Smi', but for names that 
   CONTAIN 'smi' we must read the whole book. The two queries can return different rows, so this 
   change is possible only if we really search from the beginning of the word. */

-- 13. Compare the performance of 'SELECT *' vs. 'SELECT Column1, Column2' on a table with many columns.
SELECT * FROM Person.Person;

/* MY MEASUREMENTS - SELECT *
   Operator in plan:     Clustered Index Scan
   Logical reads:        3818
*/

SELECT LastName, FirstName FROM Person.Person;

/* MY MEASUREMENTS - TWO COLUMNS
   Operator in plan:     Index Scan
   Logical reads:        105
*/
-- LastName and FirstName are both in a small nonclustered index, so the big table is not read at all.

-- 14. Identify the "Implicit Conversion" warning in an execution plan (e.g., comparing VARCHAR to NVARCHAR).
-- AccountNumber is VARCHAR, and the letter N in front of the text makes it NVARCHAR
SELECT CustomerID FROM Sales.Customer WHERE AccountNumber = N'AW00011000';

/* MY MEASUREMENTS - NVARCHAR VALUE
   Operator in plan:     Index Scan
   Logical reads:        37
   Warning in plan:      CONVERT_IMPLICIT
*/

SELECT CustomerID FROM Sales.Customer WHERE AccountNumber = 'AW00011000';

/* MY MEASUREMENTS - VARCHAR VALUE
   Operator in plan:     Index Seek
   Logical reads:        2
*/
/* NVARCHAR has a higher priority than VARCHAR, so SQL Server converts the COLUMN and not the value. 
   A converted column works like a function on the column, and the index cannot be used for a Seek. */

-- 15. Use 'UNION ALL' instead of 'UNION' and observe the removal of the "Sort (Distinct Scan)" operator.
SELECT City FROM Person.Address
UNION
SELECT Name FROM Person.StateProvince;

/* MY MEASUREMENTS - UNION
   Operator in plan:     Hash Match (Union)
   Logical reads:        216 (Address), 3 (StateProvince)
   Actual rows:          750
*/

SELECT City FROM Person.Address
UNION ALL
SELECT Name FROM Person.StateProvince;

/* MY MEASUREMENTS - UNION ALL
   Operator in plan:     Concatenation
   Logical reads:        216 (Address), 3 (StateProvince)
   Actual rows:          19795
*/
/* RESULT: UNION must remove duplicates. In my plan this is done by Hash Match (Union), and not by the operator 
   Sort (Distinct Sort) from the task: SQL Server can choose either of them. With UNION ALL this step is gone. 
   The reads are the same, because both queries read the same data. The saving is in processor and memory.
   UNION ALL is correct only if duplicates are not a problem: here it returns 19795 rows instead of 750. */

-- 16. Research why using 'NOT IN' with NULL values can be slow and problematic.
-- Employees who are not a salesperson on any order
SELECT e.BusinessEntityID FROM HumanResources.Employee e
WHERE e.BusinessEntityID NOT IN (SELECT soh.SalesPersonID FROM Sales.SalesOrderHeader soh);

/* MY MEASUREMENTS - NOT IN
   Operator in plan:     Nested Loops (Left Anti Semi Join)
   Logical reads:        2 (SalesOrderHeader), 2 (Employee)
   Actual rows:          0
*/

SELECT e.BusinessEntityID FROM HumanResources.Employee e
WHERE NOT EXISTS (SELECT 1 FROM Sales.SalesOrderHeader soh 
                  WHERE soh.SalesPersonID = e.BusinessEntityID);

/* MY MEASUREMENTS - NOT EXISTS
   Operator in plan:     Nested Loops (Left Anti Semi Join)
   Logical reads:        634 (SalesOrderHeader), 2 (Employee)
   Actual rows:          273
*/
/* RESULT: NOT IN returns 0 rows, and this is WRONG. The correct answer is 273 employees.
   WHY: Online orders have NULL in SalesPersonID. The comparison 'ID <> NULL' is never true, it is unknown, 
   so no employee can pass the filter. NOT IN has fewer reads here only because it found a NULL and stopped.
   PERFORMANCE: When the column allows NULL, the plan needs an extra check for NULL (two Anti Semi Joins instead of one).
   CONCLUSION: Use NOT EXISTS, or add 'WHERE SalesPersonID IS NOT NULL' to the subquery. */

-- 17. Refactor a query to use a Temp Table (#Temp) instead of a complex nested subquery and compare IO statistics.
-- Customers who spent more than the average customer
-- Nested subqueries: the total per customer is calculated twice
SELECT ct.CustomerID, ct.TotalSpent
FROM (SELECT soh.CustomerID, SUM(soh.TotalDue) AS TotalSpent 
      FROM Sales.SalesOrderHeader soh 
      GROUP BY soh.CustomerID) AS ct
WHERE ct.TotalSpent > (SELECT AVG(x.TotalSpent) 
                       FROM (SELECT soh2.CustomerID, SUM(soh2.TotalDue) AS TotalSpent 
                             FROM Sales.SalesOrderHeader soh2 
                             GROUP BY soh2.CustomerID) AS x);

/* MY MEASUREMENTS - NESTED SUBQUERIES
   Operator in plan:     Clustered Index Scan (2 times)
   Logical reads:        1372
*/

-- Temp table: the total per customer is calculated once
DROP TABLE IF EXISTS #TempOrders;

SELECT CustomerID, SUM(TotalDue) AS TotalSpent 
INTO #TempOrders
FROM Sales.SalesOrderHeader 
GROUP BY CustomerID;

SELECT t.CustomerID, t.TotalSpent 
FROM #TempOrders t
WHERE t.TotalSpent > (SELECT AVG(t2.TotalSpent) FROM #TempOrders t2);

/* MY MEASUREMENTS - TEMP TABLE
   Operator in plan:     Clustered Index Scan (creating #TempOrders), Table Scan (2 times, reading it)
   Logical reads:        686 (SalesOrderHeader), 100 (#TempOrders)
*/
/* RESULT: The nested version reads SalesOrderHeader twice. The temp table version reads it once and then 
   reads the small temp table twice, together 786 pages instead of 1372.
   Writing the rows into the temp table is also work, but it is not shown in these numbers. */

-- 18. Use 'EXISTS' instead of 'COUNT(*) > 0' to check for record existence and check the execution plan.
IF (SELECT COUNT(*) FROM Sales.SalesOrderDetail sod WHERE sod.OrderQty > 10) > 0
    PRINT 'COUNT: large orders exist';

/* MY MEASUREMENTS - COUNT(*) > 0
   Operator in plan:     Clustered Index Scan
   Logical reads:        15
*/

IF EXISTS (SELECT 1 FROM Sales.SalesOrderDetail sod WHERE sod.OrderQty > 10)
    PRINT 'EXISTS: large orders exist';

/* MY MEASUREMENTS - EXISTS
   Operator in plan:     Clustered Index Scan
   Logical reads:        15
*/
/* RESULT: The plan and the reads are the same. SQL Server recognized that 'COUNT(*) > 0' only asks if a row 
   exists, and it stopped at the first one in both cases. I still use EXISTS, because it clearly says what 
   I want and does not depend on SQL Server recognizing the pattern. */

-- 19. Identify a "Table Scan" in a large table and explain why it is generally bad for performance.
-- DemoOrderDetail has no clustered index (a table like this is called a heap)
SELECT * FROM dbo.DemoOrderDetail WHERE SalesOrderID = 43659;

/* MY MEASUREMENTS - TABLE SCAN
   Operator in plan:     Table Scan
   Logical reads:        1726
*/

-- The original table has a clustered index that starts with SalesOrderID
SELECT * FROM Sales.SalesOrderDetail WHERE SalesOrderID = 43659;

/* MY MEASUREMENTS - ORIGINAL TABLE
   Operator in plan:     Clustered Index Seek
   Logical reads:        3
*/
/* WHY IT IS BAD: SQL Server reads the whole table to find 12 rows, and the work grows together with the table.
   A scan is fine for small tables, or when we really need most of the rows. */

-- 20. Run a query with 'OPTION (RECOMPILE)' and research when this hint should be used.
DECLARE @CustID INT = 29844;

SELECT SalesOrderID, OrderDate FROM Sales.SalesOrderHeader WHERE CustomerID = @CustID;

/* MY MEASUREMENTS - WITHOUT RECOMPILE
   Operator in plan:     Index Seek + Key Lookup
   Logical reads:        38
   Estimated rows:       1.64575
   Actual rows:          12
*/

SELECT SalesOrderID, OrderDate FROM Sales.SalesOrderHeader WHERE CustomerID = @CustID 
OPTION (RECOMPILE);

/* MY MEASUREMENTS - WITH RECOMPILE
   Operator in plan:     Index Seek + Key Lookup
   Logical reads:        38
   Estimated rows:       6.32787
   Actual rows:          12
*/
/* RESULT: The reads are the same, but the estimate is better with RECOMPILE. Without it, SQL Server does not know 
   the value of the variable when it creates the plan, so it uses an average. With RECOMPILE it creates 
   a new plan with the real value.
   WHEN TO USE IT: for queries where different values need very different plans, and which do not run very often.
   THE PRICE: the plan is not saved, so it is created again in every run, and that uses the processor. */

SET STATISTICS IO, TIME OFF;
GO

-- CLEAN UP: Remove all Demo tables
DROP TABLE IF EXISTS #TempOrders;
DROP TABLE IF EXISTS dbo.DemoProduct;
DROP TABLE IF EXISTS dbo.DemoOrderHeader;
DROP TABLE IF EXISTS dbo.DemoOrderDetail;
