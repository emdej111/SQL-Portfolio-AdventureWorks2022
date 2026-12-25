/*
===============================================================================
FILE NAME:    01-Query-Refactoring-Optimization.sql
PROJECT:      AdventureWorks Performance Tuning
AUTHOR:       emdej111 - Monika Jurak
DATE:         26-12-2026
DESCRIPTION:  Before-and-after comparison of a refactored slow query.
===============================================================================
1. GOAL:       Return all orders from 2011 with as little reading as possible.
2. TABLES:     dbo.DemoOrderHeader (copy of Sales.SalesOrderHeader).
3. LOGIC:      - Create a copy with an index on OrderDate.
               - Run the slow version with a function on the column.
               - Rewrite the filter so that SQL Server can use the index (SARGable).
               - Compare the operator in the plan and the logical reads.
===============================================================================
*/

-- STEP 1: Create a copy of the table (the original has no index on OrderDate)
DROP TABLE IF EXISTS dbo.DemoOrderHeader;
SELECT * INTO dbo.DemoOrderHeader FROM Sales.SalesOrderHeader;

ALTER TABLE dbo.DemoOrderHeader 
ADD CONSTRAINT PK_DemoOrderHeader PRIMARY KEY (SalesOrderID); -- also creates a clustered index
CREATE NONCLUSTERED INDEX IX_DemoOrderHeader_OrderDate ON dbo.DemoOrderHeader (OrderDate);
GO

-- STEP 2: Turn on the measurements (results are in the Messages tab, the plan is turned on with Ctrl+M)
SET STATISTICS IO, TIME ON;
GO

-- STEP 3: BEFORE - the function YEAR() is applied to the column
SELECT SalesOrderID, 
       OrderDate
FROM dbo.DemoOrderHeader
WHERE YEAR(OrderDate) = 2011;

/* MY MEASUREMENTS - BEFORE (YEAR function)
   Operator in plan:     Index Scan
   Logical reads:        73
*/

-- STEP 4: AFTER - the column stands alone and is compared with a date range
SELECT SalesOrderID, 
       OrderDate
FROM dbo.DemoOrderHeader
WHERE OrderDate >= '2011-01-01' 
  AND OrderDate < '2012-01-01';

/* MY MEASUREMENTS - AFTER (date range)
   Operator in plan:     Index Seek
   Logical reads:        6
*/

SET STATISTICS IO, TIME OFF;
GO

----------------- FINAL BUSINESS REPORT -----------------
-- STEP 5: Check that both versions return the same number of orders
SELECT COUNT(*) AS OrdersBefore FROM dbo.DemoOrderHeader WHERE YEAR(OrderDate) = 2011;
SELECT COUNT(*) AS OrdersAfter FROM dbo.DemoOrderHeader WHERE OrderDate >= '2011-01-01' AND OrderDate < '2012-01-01';

-- STEP 6: Clean up
DROP TABLE IF EXISTS dbo.DemoOrderHeader;

/* LOGIC EXPLANATION:
   1. THE PROBLEM: 
      The index is sorted by OrderDate, not by YEAR(OrderDate). SQL Server must 
      calculate the year for every row, so it reads the whole index (Scan).

   2. SARGABLE: 
      A filter is SARGable when the column stands alone on one side. Then SQL 
      Server can jump directly to the first matching date and read only until 
      the last one (Seek).

   3. DATE RANGE: 
      '>= first day' and '< first day of the next year' also includes orders 
      that have a time part on 31.12. BETWEEN with '2011-12-31' would miss them.

   4. LOGICAL READS: 
      One logical read is one 8 KB page read from memory. I compare reads and 
      not milliseconds, because the time is different in every run.
*/
