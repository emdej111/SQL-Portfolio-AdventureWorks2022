/*
===============================================================================
FILE NAME:    02-Index-Impact-Analysis.sql
PROJECT:      AdventureWorks Performance Tuning
AUTHOR:       emdej111 - Monika Jurak
DATE:         26-12-2026
DESCRIPTION:  Demonstrating performance gains after adding specific indexes.
===============================================================================
1. GOAL:       Speed up the search for all orders of one customer.
2. TABLES:     dbo.DemoOrderHeader (copy of Sales.SalesOrderHeader).
3. LOGIC:      - Run the same query three times: without an index, with a simple 
                 index and with a covering index (INCLUDE).
               - Compare the operator in the plan and the logical reads.
===============================================================================
*/

-- STEP 1: Create a copy that has only a primary key
DROP TABLE IF EXISTS dbo.DemoOrderHeader;
SELECT * INTO dbo.DemoOrderHeader FROM Sales.SalesOrderHeader;

ALTER TABLE dbo.DemoOrderHeader 
ADD CONSTRAINT PK_DemoOrderHeader PRIMARY KEY (SalesOrderID);
GO

SET STATISTICS IO, TIME ON;
GO

-- STEP 2: No index on CustomerID
SELECT SalesOrderID, 
       OrderDate, 
       TotalDue
FROM dbo.DemoOrderHeader
WHERE CustomerID = 29844;

/* MY MEASUREMENTS - NO INDEX
   Operator in plan:     Clustered Index Scan
   Logical reads:        800
*/

-- STEP 3: Simple index on CustomerID
CREATE NONCLUSTERED INDEX IX_DemoOrderHeader_CustomerID 
ON dbo.DemoOrderHeader (CustomerID);
GO

SELECT SalesOrderID, 
       OrderDate, 
       TotalDue
FROM dbo.DemoOrderHeader
WHERE CustomerID = 29844;

/* MY MEASUREMENTS - SIMPLE INDEX
   Operator in plan:     Index Seek + Key Lookup
   Logical reads:        38
*/

-- STEP 4: Covering index, it also contains the columns that the query displays
DROP INDEX IX_DemoOrderHeader_CustomerID ON dbo.DemoOrderHeader;

CREATE NONCLUSTERED INDEX IX_DemoOrderHeader_CustomerID 
ON dbo.DemoOrderHeader (CustomerID) INCLUDE (OrderDate, TotalDue);
GO

SELECT SalesOrderID, 
       OrderDate, 
       TotalDue
FROM dbo.DemoOrderHeader
WHERE CustomerID = 29844;

/* MY MEASUREMENTS - COVERING INDEX
   Operator in plan:     Index Seek
   Logical reads:        2
*/

SET STATISTICS IO, TIME OFF;
GO

-- STEP 5: Clean up (the indexes are dropped together with the table)
DROP TABLE IF EXISTS dbo.DemoOrderHeader;

/* LOGIC EXPLANATION:
   1. NO INDEX: 
      The table is sorted by SalesOrderID, so orders of one customer can be 
      anywhere. SQL Server must read all pages (Clustered Index Scan).

   2. SIMPLE INDEX: 
      The index finds the orders of the customer quickly (Index Seek), but it does 
      not contain OrderDate and TotalDue. For every order SQL Server goes back 
      to the table to get them (Key Lookup).

   3. COVERING INDEX: 
      INCLUDE adds the missing columns to the index, so the table is not needed 
      at all. SalesOrderID is there automatically, because it is the clustered key.

   4. THE PRICE OF AN INDEX: 
      Every index takes space and must be updated with every INSERT, UPDATE and 
      DELETE. That is why we create indexes only for important queries.
*/
