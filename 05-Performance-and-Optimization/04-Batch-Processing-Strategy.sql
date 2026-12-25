/*
===============================================================================
FILE NAME:    04-Batch-Processing-Strategy.sql
PROJECT:      AdventureWorks Performance Tuning
AUTHOR:       emdej111 - Monika Jurak
DATE:         26-12-2026
DESCRIPTION:  Optimizing large data updates to reduce transaction log bloat.
===============================================================================
1. GOAL:       Update all orders without one huge transaction.
2. TABLES:     dbo.DemoOrderHeader (copy of Sales.SalesOrderHeader).
3. LOGIC:      - Update all rows with one statement and measure the log.
               - Update the same rows in batches of 5000 IDs with a WHILE loop.
               - Compare how much log one transaction needs.
===============================================================================
*/

-- STEP 1: Create a copy of the table
DROP TABLE IF EXISTS dbo.DemoOrderHeader;
SELECT * INTO dbo.DemoOrderHeader FROM Sales.SalesOrderHeader;

ALTER TABLE dbo.DemoOrderHeader 
ADD CONSTRAINT PK_DemoOrderHeader PRIMARY KEY (SalesOrderID);

SELECT MIN(SalesOrderID) AS FirstID, 
       MAX(SalesOrderID) AS LastID, 
       COUNT(*) AS TotalRows 
FROM dbo.DemoOrderHeader;
GO

-- STEP 2: Everything in one transaction
SET STATISTICS IO ON;
BEGIN TRANSACTION;

UPDATE dbo.DemoOrderHeader
SET Freight = Freight * 1.10;

SET STATISTICS IO OFF;

-- how many bytes of the transaction log this transaction used
SELECT dt.database_transaction_log_bytes_used AS LogBytesUsed
FROM sys.dm_tran_database_transactions dt
WHERE dt.transaction_id = CURRENT_TRANSACTION_ID()
  AND dt.database_id = DB_ID();

COMMIT TRANSACTION;
GO

/* MY MEASUREMENTS - ONE TRANSACTION
   Operator in plan:     Clustered Index Scan + Clustered Index Update
   Logical reads:        8509
   Log bytes used:       9251308
*/

-- STEP 3: Create a fresh copy, so that both versions start from the same state
DROP TABLE IF EXISTS dbo.DemoOrderHeader;
SELECT * INTO dbo.DemoOrderHeader FROM Sales.SalesOrderHeader;

ALTER TABLE dbo.DemoOrderHeader 
ADD CONSTRAINT PK_DemoOrderHeader PRIMARY KEY (SalesOrderID);
GO

-- STEP 4: The same update in batches, every batch is a separate transaction
DECLARE @BatchSize INT = 5000;
DECLARE @StartID INT;
DECLARE @LastID INT;

SELECT @StartID = MIN(SalesOrderID), 
       @LastID = MAX(SalesOrderID) 
FROM dbo.DemoOrderHeader;

WHILE @StartID <= @LastID
BEGIN
    SET STATISTICS IO ON;
    BEGIN TRANSACTION;

    UPDATE dbo.DemoOrderHeader
    SET Freight = Freight * 1.10
    WHERE SalesOrderID >= @StartID 
      AND SalesOrderID < @StartID + @BatchSize;

    SET STATISTICS IO OFF;

    SELECT @StartID AS BatchStartID,
           dt.database_transaction_log_bytes_used AS LogBytesUsed
    FROM sys.dm_tran_database_transactions dt
    WHERE dt.transaction_id = CURRENT_TRANSACTION_ID()
      AND dt.database_id = DB_ID();

    COMMIT TRANSACTION; -- locks are released after every batch

    SET @StartID = @StartID + @BatchSize; -- without this line the loop would never end
END;
GO

/* MY MEASUREMENTS - BATCHES
   Operator in plan:     Clustered Index Update (in every batch)
   Logical reads:        1394, 1363, 1349, 1349, 1344, 1342, 391
   Log bytes used:       1559808, 1538640, 1530580, 1532424, 1532980, 1526764, 445796
*/

-- STEP 5: Clean up
DROP TABLE IF EXISTS dbo.DemoOrderHeader;

/* LOGIC EXPLANATION:
   1. THE PROBLEM: 
      One UPDATE of all rows is one transaction. The log space it uses cannot be 
      reused until it finishes, and other users may wait for the locked rows.

   2. WHILE LOOP: 
      @StartID moves by 5000 in every step, so each UPDATE takes the next range 
      of IDs. The filter uses the primary key, so finding the range is fast.

   3. WHAT THE MEASUREMENTS SHOW: 
      The total log is NOT smaller with batches. The difference is that the 
      biggest single transaction needs about 1.5 MB instead of about 9 MB.

   4. WHY 8509 READS, WHEN THE TABLE HAS ONLY 792 PAGES: 
      - The option READ_COMMITTED_SNAPSHOT is ON in this database, so SQL Server 
        keeps row versions. The first UPDATE adds 14 bytes to every row for this 
        (the average row grew from 196 to 210 bytes).
      - The pages were already full, so the bigger rows do not fit anymore. SQL 
        Server must split the pages, and the table grew from 792 to 1562 pages.
      - Page splits cost many additional reads and also additional log. This is 
        why STEP 3 creates a fresh copy: a second UPDATE of the same table would 
        not have page splits, and the comparison would not be fair.

   5. WHY BATCHES HELP: 
      Between the batches SQL Server can reuse the log space of finished batches, 
      so the log file does not have to grow. In the SIMPLE recovery model this 
      happens after a checkpoint, in the FULL model after a log backup.

   6. THE PRICE: 
      The batches are separate transactions. If the script stops in the middle, 
      the finished batches stay saved, so we must know where to continue.

   7. NOTE: 
      The number of log bytes changes a little in every run.
*/
