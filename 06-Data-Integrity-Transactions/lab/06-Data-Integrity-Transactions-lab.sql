/*
===============================================================================
SQL BOOTCAMP: 06-DATA INTEGRITY & TRANSACTIONS (20 CHALLENGES)
PROJECT:       AdventureWorks Mastery Lab
AUTHOR:        emdej111 - Monika Jurak
DATE:          07-01-2026
DESCRIPTION:   Mastering Transactions, Error Handling, and Constraints.
INSTRUCTIONS:  Solve each task. Use BEGIN TRAN, COMMIT, and ROLLBACK carefully.
===============================================================================
*/

-- ============================================================================
-- LEVEL 14: TRANSACTIONS & ERROR HANDLING (10 TASKS)
-- ============================================================================

-- PREPARATION: I work on copies, so the original AdventureWorks tables are never changed
DROP TABLE IF EXISTS dbo.DemoOrderDetail;
DROP TABLE IF EXISTS dbo.DemoProduct;

SELECT * INTO dbo.DemoProduct FROM Production.Product;
SELECT * INTO dbo.DemoOrderDetail FROM Sales.SalesOrderDetail;

-- SELECT INTO does not copy the keys, so I add them
ALTER TABLE dbo.DemoProduct ADD CONSTRAINT PK_DemoProduct PRIMARY KEY (ProductID);
ALTER TABLE dbo.DemoOrderDetail 
ADD CONSTRAINT FK_DemoOrderDetail_Product FOREIGN KEY (ProductID) 
    REFERENCES dbo.DemoProduct (ProductID);

-- 01. Perform a basic UPDATE on a product price inside a transaction, 
--     then use ROLLBACK and verify the price didn't change.
SELECT ProductID, ListPrice FROM dbo.DemoProduct WHERE ProductID = 707; -- before

BEGIN TRANSACTION;
    UPDATE dbo.DemoProduct SET ListPrice = 99.99 WHERE ProductID = 707;
    SELECT ProductID, ListPrice FROM dbo.DemoProduct WHERE ProductID = 707; -- inside the transaction: 99.99
ROLLBACK TRANSACTION;

SELECT ProductID, ListPrice FROM dbo.DemoProduct WHERE ProductID = 707; -- the old price is back

-- 02. Perform the same UPDATE but use COMMIT and verify the change is permanent.
BEGIN TRANSACTION;
    UPDATE dbo.DemoProduct SET ListPrice = 99.99 WHERE ProductID = 707;
COMMIT TRANSACTION;

SELECT ProductID, ListPrice FROM dbo.DemoProduct WHERE ProductID = 707; -- 99.99 is saved

-- 03. Use a TRY...CATCH block to handle a "Divide by Zero" error inside a script.
BEGIN TRY
    SELECT 10 / 0 AS Result;
END TRY
BEGIN CATCH
    PRINT 'Error ' + CAST(ERROR_NUMBER() AS VARCHAR) + ': ' + ERROR_MESSAGE();
END CATCH;

-- 04. Write a transaction that attempts to delete a product that has sales history. 
--     Catch the Foreign Key error and print a custom message.
BEGIN TRY
    BEGIN TRANSACTION;
    DELETE FROM dbo.DemoProduct WHERE ProductID = 707;
    COMMIT TRANSACTION;
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0
        ROLLBACK TRANSACTION;

    IF ERROR_NUMBER() = 547 -- 547 = a FOREIGN KEY or CHECK constraint was broken
        PRINT 'This product cannot be deleted, because it has sales history.';
    ELSE
        PRINT 'Unexpected error: ' + ERROR_MESSAGE();
END CATCH;

-- 05. Use 'XACT_STATE()' to check if a transaction is still valid after an error.
-- Example A: a broken FOREIGN KEY, the transaction is still valid
BEGIN TRY
    BEGIN TRANSACTION;
    DELETE FROM dbo.DemoProduct WHERE ProductID = 707;
    COMMIT TRANSACTION;
END TRY
BEGIN CATCH
    SELECT XACT_STATE() AS StateAfterForeignKeyError; -- 1
    ROLLBACK TRANSACTION;
END CATCH;

-- Example B: a conversion error, the transaction is not valid anymore
BEGIN TRY
    BEGIN TRANSACTION;
    SELECT CAST('abc' AS INT) AS Number;
    COMMIT TRANSACTION;
END TRY
BEGIN CATCH
    SELECT XACT_STATE() AS StateAfterConversionError; -- -1
    ROLLBACK TRANSACTION;
END CATCH;

SELECT XACT_STATE() AS StateWithoutTransaction; -- 0
/* XACT_STATE() returns:
      1  = there is an open transaction and it is valid (COMMIT or ROLLBACK are possible)
      0  = there is no open transaction
     -1  = there is an open transaction, but only ROLLBACK is possible */

-- 06. Create a "Nested Transaction" (Transaction inside a Transaction) and 
--     research how @@TRANCOUNT works.
BEGIN TRANSACTION;
    PRINT 'After the first BEGIN: ' + CAST(@@TRANCOUNT AS VARCHAR); -- 1
    UPDATE dbo.DemoProduct SET ListPrice = 10 WHERE ProductID = 708;

    BEGIN TRANSACTION;
        PRINT 'After the second BEGIN: ' + CAST(@@TRANCOUNT AS VARCHAR); -- 2
        UPDATE dbo.DemoProduct SET ListPrice = 20 WHERE ProductID = 711;
    COMMIT TRANSACTION;
    PRINT 'After the inner COMMIT: ' + CAST(@@TRANCOUNT AS VARCHAR); -- 1

ROLLBACK TRANSACTION;
PRINT 'After ROLLBACK: ' + CAST(@@TRANCOUNT AS VARCHAR); -- 0

SELECT ProductID, ListPrice FROM dbo.DemoProduct WHERE ProductID IN (708, 711); -- both old prices are back
/* LOGIC EXPLANATION:
   1. @@TRANCOUNT counts open transactions. BEGIN adds 1 and COMMIT takes 1 away.
   2. The inner COMMIT does not save anything, it only lowers the counter. The data 
      is saved when the last COMMIT brings the counter to 0.
   3. ROLLBACK cancels everything and sets the counter to 0, even the part that was 
      "committed" in the inner transaction.
*/

-- 07. Use 'SAVE TRANSACTION' to create a savepoint, perform an update, 
--     rollback to the savepoint, and commit the rest.
BEGIN TRANSACTION;
    UPDATE dbo.DemoProduct SET ListPrice = 50 WHERE ProductID = 708; -- this change stays

    SAVE TRANSACTION BeforeSecondUpdate;
    UPDATE dbo.DemoProduct SET ListPrice = 60 WHERE ProductID = 711; -- this change is cancelled
    ROLLBACK TRANSACTION BeforeSecondUpdate; -- goes back only to the savepoint

COMMIT TRANSACTION;

SELECT ProductID, ListPrice FROM dbo.DemoProduct WHERE ProductID IN (708, 711); -- 708 = 50, 711 = old price

-- 08. Write a script that updates two different tables within one transaction. 
--     Ensure if one fails, both rollback.
BEGIN TRY
    BEGIN TRANSACTION;

    UPDATE dbo.DemoProduct 
    SET ListPrice = 77 
    WHERE ProductID = 712; -- succeeds

    UPDATE dbo.DemoOrderDetail 
    SET ProductID = 999999 
    WHERE SalesOrderDetailID = 1; -- fails, product 999999 does not exist

    COMMIT TRANSACTION;
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0
        ROLLBACK TRANSACTION;
    PRINT 'Both updates were cancelled: ' + ERROR_MESSAGE();
END CATCH;

SELECT ProductID, ListPrice FROM dbo.DemoProduct WHERE ProductID = 712; -- not 77, the first update was cancelled too

-- 09. Research 'SET XACT_ABORT ON' and write a script demonstrating its effect.
-- NOTE: Both examples show error 547 in the results. This is expected, because there is no TRY...CATCH.

-- Example A: XACT_ABORT OFF (default) - the script continues after the error
SET XACT_ABORT OFF;
BEGIN TRANSACTION;
    UPDATE dbo.DemoProduct SET ListPrice = 11 WHERE ProductID = 713;
    DELETE FROM dbo.DemoProduct WHERE ProductID = 707; -- error, but the next line still runs
COMMIT TRANSACTION;
GO
SELECT ProductID, ListPrice FROM dbo.DemoProduct WHERE ProductID = 713; -- 11, half of the work was saved
GO

-- Example B: XACT_ABORT ON - the error stops the batch and cancels the transaction
SET XACT_ABORT ON;
BEGIN TRANSACTION;
    UPDATE dbo.DemoProduct SET ListPrice = 22 WHERE ProductID = 713;
    DELETE FROM dbo.DemoProduct WHERE ProductID = 707; -- error, automatic ROLLBACK
COMMIT TRANSACTION; -- never reached
GO
SELECT ProductID, ListPrice FROM dbo.DemoProduct WHERE ProductID = 713; -- still 11, nothing was saved
SET XACT_ABORT OFF; -- back to the default setting
GO

-- 10. Simulate a "Deadlock" scenario between two query windows (Theoretical or lab task).
/* HOW TO RUN IT: 
      The code is commented out on purpose. A deadlock needs two sessions, and in one session 
      this code would not cause a deadlock.
      1. Run the PREPARATION from the beginning of this script (it creates dbo.DemoProduct).
      2. Open two query windows, copy SESSION 1 into the first and SESSION 2 into the second.
      3. Run the steps alternately, in the order STEP 1, 2, 3, 4, 5.
      4. At the end run the clean up from the end of this script (it drops the Demo tables).

-- ===== SESSION 1 (first window) =====

-- STEP 1: lock product 707
BEGIN TRANSACTION;
UPDATE dbo.DemoProduct SET ListPrice = 1 WHERE ProductID = 707;

-- STEP 3: ask for product 708 (this window now waits for SESSION 2)
UPDATE dbo.DemoProduct SET ListPrice = 1 WHERE ProductID = 708;

-- STEP 5: cancel the transaction, if it is still open
IF @@TRANCOUNT > 0 
    ROLLBACK TRANSACTION;

-- ===== SESSION 2 (second window) =====

-- STEP 2: lock product 708
BEGIN TRANSACTION;
UPDATE dbo.DemoProduct SET ListPrice = 2 WHERE ProductID = 708;

-- STEP 4: ask for product 707 (this closes the circle, and the deadlock happens)
UPDATE dbo.DemoProduct SET ListPrice = 2 WHERE ProductID = 707;

-- STEP 5: cancel the transaction, if it is still open
IF @@TRANCOUNT > 0 
    ROLLBACK TRANSACTION;
*/

/* RESULT: After a few seconds one of the two windows gets this error:
      Msg 1205: Transaction (Process ID ...) was deadlocked on lock resources with another process 
      and has been chosen as the deadlock victim. Rerun the transaction.

   WHY IT HAPPENS: 
      The two transactions take the same locks in the opposite order. SESSION 1 holds 707 and wants 708, 
      SESSION 2 holds 708 and wants 707. Neither can continue, so SQL Server cancels one of them 
      (the "deadlock victim") and the other one continues normally.

   HOW TO AVOID IT: 
      1. Always update the rows and tables in the same order in every script.
      2. Keep transactions short.
      3. Catch error 1205 and run the transaction again.
*/

-- ============================================================================
-- LEVEL 15: CONSTRAINTS & DATA VALIDATION (10 TASKS)
-- ============================================================================

-- 11. Create a dummy table with a PRIMARY KEY and try to insert a duplicate ID.
DROP TABLE IF EXISTS dbo.DemoChild;
DROP TABLE IF EXISTS dbo.DemoParent;

CREATE TABLE dbo.DemoParent (
    ParentID INT PRIMARY KEY,
    Name NVARCHAR(50) NOT NULL,
    Email NVARCHAR(100),
    Price MONEY
);

INSERT INTO dbo.DemoParent (ParentID, Name, Email, Price)
VALUES (1, 'First', 'first@example.com', 10),
       (2, 'Second', 'second@example.com', 20),
       (3, 'Third', 'third@example.com', 30);

BEGIN TRY
    INSERT INTO dbo.DemoParent (ParentID, Name, Email, Price)
    VALUES (1, 'Duplicate', 'duplicate@example.com', 40);
END TRY
BEGIN CATCH
    PRINT 'Duplicate ID: ' + ERROR_MESSAGE();
END CATCH;

-- 12. Add a CHECK constraint to your dummy table (e.g., Price > 0) and 
--     test it with an invalid insert.
ALTER TABLE dbo.DemoParent 
ADD CONSTRAINT CK_DemoParent_Price CHECK (Price > 0);

BEGIN TRY
    INSERT INTO dbo.DemoParent (ParentID, Name, Email, Price)
    VALUES (4, 'Negative', 'negative@example.com', -5);
END TRY
BEGIN CATCH
    PRINT 'Invalid price: ' + ERROR_MESSAGE();
END CATCH;
-- A NULL price would be accepted, because CHECK rejects only rows where the condition is false

-- 13. Create a FOREIGN KEY relationship between two dummy tables and 
--     test referential integrity by deleting a parent row.
CREATE TABLE dbo.DemoChild (
    ChildID INT IDENTITY(1,1) PRIMARY KEY,
    ParentID INT NOT NULL,
    Note NVARCHAR(50),
    CONSTRAINT FK_DemoChild_Parent FOREIGN KEY (ParentID) REFERENCES dbo.DemoParent (ParentID)
);

INSERT INTO dbo.DemoChild (ParentID, Note)
VALUES (1, 'Child A of parent 1'),
       (1, 'Child B of parent 1'),
       (2, 'Child of parent 2');

BEGIN TRY
    DELETE FROM dbo.DemoParent WHERE ParentID = 1;
END TRY
BEGIN CATCH
    PRINT 'Parent has children: ' + ERROR_MESSAGE();
END CATCH;

-- 14. Use 'ALTER TABLE' to add a UNIQUE constraint to an Email column.
ALTER TABLE dbo.DemoParent 
ADD CONSTRAINT UQ_DemoParent_Email UNIQUE (Email);

BEGIN TRY
    INSERT INTO dbo.DemoParent (ParentID, Name, Email, Price)
    VALUES (5, 'Same email', 'first@example.com', 50);
END TRY
BEGIN CATCH
    PRINT 'Duplicate email: ' + ERROR_MESSAGE();
END CATCH;
/* UNIQUE vs. PRIMARY KEY: a table can have only one PRIMARY KEY, but many UNIQUE constraints.
   A PRIMARY KEY does not allow NULL, and UNIQUE in SQL Server allows one NULL. */

-- 15. Research 'ON DELETE CASCADE' and demonstrate how it automatically 
--     cleans up child records.
-- An existing key cannot be changed, so I drop it and create it again with CASCADE
ALTER TABLE dbo.DemoChild DROP CONSTRAINT FK_DemoChild_Parent;
ALTER TABLE dbo.DemoChild 
ADD CONSTRAINT FK_DemoChild_Parent FOREIGN KEY (ParentID) 
    REFERENCES dbo.DemoParent (ParentID) ON DELETE CASCADE;

SELECT * FROM dbo.DemoChild; -- 3 rows
DELETE FROM dbo.DemoParent WHERE ParentID = 1;
SELECT * FROM dbo.DemoChild; -- 1 row, both children of parent 1 were deleted automatically
/* CASCADE is practical, but also dangerous: one DELETE can remove many rows in other tables without a warning. */

-- 16. Use 'IDENTITY_INSERT ON' to manually insert a value into an Identity column.
SET IDENTITY_INSERT dbo.DemoChild ON;

INSERT INTO dbo.DemoChild (ChildID, ParentID, Note) -- the column list is required
VALUES (100, 2, 'Manual ID');

SET IDENTITY_INSERT dbo.DemoChild OFF; -- only one table at a time can have it ON

INSERT INTO dbo.DemoChild (ParentID, Note)
VALUES (3, 'Automatic ID');

SELECT * FROM dbo.DemoChild; -- the automatic ID continues from the highest value: 101

-- 17. Find all disabled constraints in the AdventureWorks database using a system view.
SELECT fk.name AS ConstraintName, 
       'FOREIGN KEY' AS ConstraintType
FROM sys.foreign_keys fk
WHERE fk.is_disabled = 1
UNION ALL
SELECT cc.name, 
       'CHECK'
FROM sys.check_constraints cc
WHERE cc.is_disabled = 1;
-- Result: 0 rows, AdventureWorks has no disabled constraints

-- To prove that the query works, I disable one constraint on my own table and run it again
ALTER TABLE dbo.DemoParent NOCHECK CONSTRAINT CK_DemoParent_Price;

SELECT cc.name AS ConstraintName, 
       'CHECK' AS ConstraintType
FROM sys.check_constraints cc
WHERE cc.is_disabled = 1;

ALTER TABLE dbo.DemoParent WITH CHECK CHECK CONSTRAINT CK_DemoParent_Price; -- enable it and check the existing rows
/* PRIMARY KEY and UNIQUE are not in the list, because they are enforced by an index and cannot be disabled this way. */

-- 18. Write a script that uses 'RAISERROR' or 'THROW' to stop execution if 
--     a business condition is met (e.g., trying to sell more stock than available).
DECLARE @RequestedQty INT = 5000;
DECLARE @StockQty INT;

SELECT @StockQty = SUM(Quantity) 
FROM Production.ProductInventory 
WHERE ProductID = 707;

BEGIN TRY
    IF @RequestedQty > @StockQty
        THROW 50001, 'Not enough products in stock.', 1; -- own error numbers must be 50000 or higher

    PRINT 'The order was accepted.'; -- skipped, because THROW jumps to CATCH
END TRY
BEGIN CATCH
    PRINT 'The order was stopped: ' + ERROR_MESSAGE();
END CATCH;
/* THROW is the newer command and Microsoft recommends it instead of RAISERROR.
   Without TRY...CATCH, THROW stops the whole batch. */

-- 19. Identify all tables in AdventureWorks that have a 'CHECK' constraint.
SELECT s.name AS SchemaName, 
       t.name AS TableName, 
       COUNT(*) AS CheckConstraints
FROM sys.check_constraints cc
JOIN sys.tables t 
    ON cc.parent_object_id = t.object_id
JOIN sys.schemas s 
    ON t.schema_id = s.schema_id
WHERE s.name <> 'dbo' -- skips my own Demo tables
GROUP BY s.name, t.name
ORDER BY SchemaName, TableName;

-- 20. Research the difference between 'DELETE' and 'TRUNCATE' in terms of 
--     transaction logging and identity resets.
-- DELETE keeps the identity counter
DELETE FROM dbo.DemoChild;
INSERT INTO dbo.DemoChild (ParentID, Note) VALUES (2, 'After DELETE');
SELECT ChildID, Note FROM dbo.DemoChild; -- continues with 102

-- TRUNCATE resets the identity counter
TRUNCATE TABLE dbo.DemoChild;
INSERT INTO dbo.DemoChild (ParentID, Note) VALUES (2, 'After TRUNCATE');
SELECT ChildID, Note FROM dbo.DemoChild; -- starts again with 1

-- TRUNCATE can also be cancelled inside a transaction
BEGIN TRANSACTION;
    TRUNCATE TABLE dbo.DemoChild;
ROLLBACK TRANSACTION;
SELECT COUNT(*) AS RowsAfterRollback FROM dbo.DemoChild; -- 1
/* DELETE vs. TRUNCATE:
   1. LOGGING: DELETE writes every deleted row into the transaction log. TRUNCATE only 
      writes which data pages were released, so it is much faster on big tables.
   2. IDENTITY: DELETE continues with the next number, TRUNCATE starts from the beginning.
   3. WHERE: DELETE can remove only some rows, TRUNCATE always removes all of them.
   4. FOREIGN KEY: TRUNCATE is not allowed on a table that another table references.
   5. ROLLBACK: Both can be cancelled inside a transaction. */

-- CLEAN UP: Remove all Demo tables (tables with a FOREIGN KEY first)
DROP TABLE IF EXISTS dbo.DemoChild;
DROP TABLE IF EXISTS dbo.DemoParent;
DROP TABLE IF EXISTS dbo.DemoOrderDetail;
DROP TABLE IF EXISTS dbo.DemoProduct;
