/*
===============================================================================
FILE NAME:    03-Temp-Table-vs-Table-Variable.sql
PROJECT:      AdventureWorks Performance Tuning
AUTHOR:       emdej111 - Monika Jurak
DATE:         26-12-2026
DESCRIPTION:  Comparing performance for intermediate data storage.
===============================================================================
1. GOAL:       Compare #TempOrders and @TableOrders in the same query.
2. TABLES:     Sales.SalesOrderHeader, Sales.SalesOrderDetail (only reading), 
               #TempOrders, @TableOrders (temporary, in tempdb).
3. LOGIC:      - Save the same rows into a temp table and into a table variable.
               - Run the same JOIN with both.
               - Compare the estimated rows, the operators and the logical reads.
===============================================================================
*/

-- STEP 1: Create and fill the temp table
DROP TABLE IF EXISTS #TempOrders;
CREATE TABLE #TempOrders (
    SalesOrderID INT PRIMARY KEY,
    CustomerID INT
);

INSERT INTO #TempOrders (SalesOrderID, CustomerID)
SELECT SalesOrderID, CustomerID 
FROM Sales.SalesOrderHeader;
GO

-- STEP 2: Query with the temp table
SET STATISTICS IO, TIME ON;

SELECT t.SalesOrderID,
       sod.ProductID,
       sod.LineTotal
FROM #TempOrders t
JOIN Sales.SalesOrderDetail sod 
    ON t.SalesOrderID = sod.SalesOrderID
WHERE t.CustomerID = 29844;

SET STATISTICS IO, TIME OFF;
GO

/* MY MEASUREMENTS - TEMP TABLE
   Operator in plan:     Clustered Index Scan (#TempOrders) + Clustered Index Seek (SalesOrderDetail)
   Logical reads:        68 (#TempOrders), 40 (SalesOrderDetail)
   Estimated rows:       6.32787 (#TempOrders)
   Actual rows:          12 (#TempOrders)
*/

-- STEP 3: The same with a table variable (it exists only until GO, so everything is in one batch)
DECLARE @TableOrders TABLE (
    SalesOrderID INT PRIMARY KEY,
    CustomerID INT
);

INSERT INTO @TableOrders (SalesOrderID, CustomerID)
SELECT SalesOrderID, CustomerID 
FROM Sales.SalesOrderHeader;

SET STATISTICS IO, TIME ON;

SELECT t.SalesOrderID,
       sod.ProductID,
       sod.LineTotal
FROM @TableOrders t
JOIN Sales.SalesOrderDetail sod 
    ON t.SalesOrderID = sod.SalesOrderID
WHERE t.CustomerID = 29844;

SET STATISTICS IO, TIME OFF;
GO

/* MY MEASUREMENTS - TABLE VARIABLE
   Operator in plan:     Clustered Index Scan (@TableOrders) + Clustered Index Seek (SalesOrderDetail)
   Logical reads:        68 (@TableOrders), 58 (SalesOrderDetail)
   Estimated rows:       177.384 (@TableOrders)
   Actual rows:          12 (@TableOrders)
*/

-- STEP 4: Clean up (the table variable is removed automatically at the end of the batch)
DROP TABLE IF EXISTS #TempOrders;

/* LOGIC EXPLANATION:
   1. THE RESULT: 
      The operators are the same and both queries return the same rows. The big 
      difference is in the estimate: 12 rows were found, SQL Server expected 
      about 6 from the temp table and about 177 from the table variable.

   2. WHY THE ESTIMATE IS DIFFERENT: 
      A temp table has statistics about the values in its columns, like a normal 
      table. A table variable has no column statistics, so SQL Server knows only 
      the number of rows and must guess how many belong to customer 29844.

   3. WHY IT MATTERS: 
      The plan is chosen from the estimate. Here the wrong guess caused only a 
      few more reads, but in a bigger query it can lead to a bad type of JOIN.

   4. OTHER DIFFERENCES: 
      - A temp table is visible until the end of the session, a table variable 
        only until the end of the batch.
      - ROLLBACK cancels changes in a temp table, but not in a table variable.

   5. WHEN TO USE WHICH: 
      A table variable is fine for a small number of rows. For bigger data, or 
      when we filter and join it, a temp table is a safer choice.
*/
