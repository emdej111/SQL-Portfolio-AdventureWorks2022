/*
===============================================================================
FILE NAME:    03-Data-Cleanup-Constraint-Check.sql
PROJECT:      AdventureWorks Data Quality Audit
AUTHOR:       emdej111 - Monika Jurak
DATE:         26-12-2026
DESCRIPTION:  Script to identify and fix orphaned records.
===============================================================================
1. GOAL:       Find order items without an order, remove them and prevent new ones.
2. TABLES:     dbo.DemoOrderHeader (copy of Sales.SalesOrderHeader), 
               dbo.DemoOrderDetail (copy of Sales.SalesOrderDetail).
3. LOGIC:      - Create orphaned records on purpose by deleting three orders.
               - Find the orphans with LEFT JOIN and IS NULL.
               - Delete them in a transaction and add a FOREIGN KEY.
===============================================================================
*/

-- STEP 1: Create copies of both tables (SELECT INTO copies the data, but not the keys)
DROP TABLE IF EXISTS dbo.DemoOrderDetail;
DROP TABLE IF EXISTS dbo.DemoOrderHeader;

SELECT * INTO dbo.DemoOrderHeader FROM Sales.SalesOrderHeader;
SELECT * INTO dbo.DemoOrderDetail FROM Sales.SalesOrderDetail;

ALTER TABLE dbo.DemoOrderHeader 
ADD CONSTRAINT PK_DemoOrderHeader PRIMARY KEY (SalesOrderID);

-- STEP 2: Create the problem - without a FOREIGN KEY we can delete an order and leave its items
DELETE FROM dbo.DemoOrderHeader
WHERE SalesOrderID IN (43659, 43660, 43661);

-- STEP 3: Find the orphaned records
SELECT od.SalesOrderID,
       COUNT(*) AS OrphanedItems,
       SUM(od.LineTotal) AS OrphanedValue
FROM dbo.DemoOrderDetail od
LEFT JOIN dbo.DemoOrderHeader oh 
    ON od.SalesOrderID = oh.SalesOrderID
WHERE oh.SalesOrderID IS NULL -- the item exists, but its order does not
GROUP BY od.SalesOrderID;

-- STEP 4: Try to add the FOREIGN KEY while the orphans still exist (expected: error)
BEGIN TRY
    ALTER TABLE dbo.DemoOrderDetail 
    ADD CONSTRAINT FK_DemoOrderDetail_Header FOREIGN KEY (SalesOrderID) 
        REFERENCES dbo.DemoOrderHeader (SalesOrderID);
END TRY
BEGIN CATCH
    PRINT 'The key was not added: ' + ERROR_MESSAGE();
END CATCH;

-- STEP 5: Delete the orphans in a transaction
BEGIN TRY
    BEGIN TRANSACTION;

    DELETE FROM dbo.DemoOrderDetail
    WHERE NOT EXISTS (SELECT 1 FROM dbo.DemoOrderHeader oh 
                      WHERE oh.SalesOrderID = DemoOrderDetail.SalesOrderID);

    COMMIT TRANSACTION;
    PRINT 'Orphaned items were deleted.';
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0
        ROLLBACK TRANSACTION;
    PRINT 'Cleanup failed: ' + ERROR_MESSAGE();
END CATCH;

-- STEP 6: Add the FOREIGN KEY again, now the data is clean
ALTER TABLE dbo.DemoOrderDetail 
ADD CONSTRAINT FK_DemoOrderDetail_Header FOREIGN KEY (SalesOrderID) 
    REFERENCES dbo.DemoOrderHeader (SalesOrderID);

-- STEP 7: Repeat the mistake from STEP 2 (expected: the key stops it)
BEGIN TRY
    DELETE FROM dbo.DemoOrderHeader
    WHERE SalesOrderID = 43662;
END TRY
BEGIN CATCH
    PRINT 'The order was not deleted: ' + ERROR_MESSAGE();
END CATCH;

----------------- FINAL BUSINESS REPORT -----------------
-- STEP 8: Check that no orphans are left (expected: 0)
SELECT COUNT(*) AS OrphanedItems
FROM dbo.DemoOrderDetail od
LEFT JOIN dbo.DemoOrderHeader oh 
    ON od.SalesOrderID = oh.SalesOrderID
WHERE oh.SalesOrderID IS NULL;

-- STEP 9: Clean up (the table with the FOREIGN KEY must be dropped first)
DROP TABLE IF EXISTS dbo.DemoOrderDetail;
DROP TABLE IF EXISTS dbo.DemoOrderHeader;

/* LOGIC EXPLANATION:
   1. ORPHANED RECORD: 
      A row whose parent does not exist. Here it is an order item that points 
      to an order that was deleted.

   2. LEFT JOIN + IS NULL: 
      LEFT JOIN keeps all items. If there is no matching order, the columns 
      from the order table are NULL, and the WHERE filter keeps only those rows.

   3. DELETE WITH NOT EXISTS: 
      For every item we check if its order exists. The column in the subquery 
      has its table name in front, so it is clear which table it comes from.

   4. FOREIGN KEY: 
      SQL Server checks the existing data before it adds the key, so the 
      orphans must be removed first. After that, the key prevents new ones.

   5. DELETE IS NOT ALWAYS THE RIGHT FIX: 
      In real life the orphans should first be shown to the data owner, because 
      maybe the missing order should be restored instead.
*/
