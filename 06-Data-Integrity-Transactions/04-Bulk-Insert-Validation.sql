/*
===============================================================================
FILE NAME:    04-Bulk-Insert-Validation.sql
PROJECT:      AdventureWorks Data Import
AUTHOR:       emdej111 - Monika Jurak
DATE:         26-12-2026
DESCRIPTION:  Handling data integrity during large-scale imports.
===============================================================================
1. GOAL:       Import only valid products and show why the others were rejected.
2. TABLES:     dbo.DemoStagingProduct (new, input data), 
               dbo.DemoProduct (copy of four columns of Production.Product), 
               Production.ProductSubcategory.
3. LOGIC:      - Load all rows into a staging table that has no rules.
               - Mark every invalid row with the reason.
               - Insert only valid rows into the final table, in a transaction.
===============================================================================
*/

-- STEP 1: Create the final table with its rules
DROP TABLE IF EXISTS dbo.DemoProduct;
SELECT ProductNumber, 
       Name, 
       ListPrice, 
       ProductSubcategoryID 
INTO dbo.DemoProduct 
FROM Production.Product;

ALTER TABLE dbo.DemoProduct ADD CONSTRAINT UQ_DemoProduct_Number UNIQUE (ProductNumber);
ALTER TABLE dbo.DemoProduct ADD CONSTRAINT CK_DemoProduct_Price CHECK (ListPrice >= 0);

-- STEP 2: Create the staging table, all columns allow NULL so that every row can be loaded
DROP TABLE IF EXISTS dbo.DemoStagingProduct;
CREATE TABLE dbo.DemoStagingProduct (
    RowID INT IDENTITY(1,1) PRIMARY KEY,
    ProductNumber NVARCHAR(25),
    Name NVARCHAR(50),
    ListPrice MONEY,
    ProductSubcategoryID INT,
    ErrorMessage NVARCHAR(100) -- stays NULL for valid rows
);

-- STEP 3: Load the data (with a real file, BULK INSERT would be used here)
-- 504 valid rows, made from the existing products with a new product number
INSERT INTO dbo.DemoStagingProduct (ProductNumber, Name, ListPrice, ProductSubcategoryID)
SELECT 'NEW-' + ProductNumber, Name, ListPrice, ProductSubcategoryID
FROM Production.Product;

-- 6 invalid rows, added on purpose
INSERT INTO dbo.DemoStagingProduct (ProductNumber, Name, ListPrice, ProductSubcategoryID)
VALUES (NULL,         'Test - no number',        10.00, 1),
       ('BAD-0001',   'Test - negative price',   -5.00, 1),
       ('BAD-0002',   'Test - wrong category',   10.00, 999),
       ('BAD-0003',   'Test - duplicate A',      10.00, 1),
       ('BAD-0003',   'Test - duplicate B',      12.00, 1),
       ('HL-U509-R',  'Test - already exists',   10.00, 31);

-- STEP 4: Validate the rows, each UPDATE checks one rule
UPDATE dbo.DemoStagingProduct
SET ErrorMessage = 'Missing product number'
WHERE ProductNumber IS NULL;

UPDATE dbo.DemoStagingProduct
SET ErrorMessage = 'Missing or negative price'
WHERE ErrorMessage IS NULL 
  AND (ListPrice IS NULL OR ListPrice < 0);

UPDATE dbo.DemoStagingProduct
SET ErrorMessage = 'Subcategory does not exist'
WHERE ErrorMessage IS NULL
  AND ProductSubcategoryID IS NOT NULL -- products without a subcategory are allowed
  AND ProductSubcategoryID NOT IN (SELECT ps.ProductSubcategoryID FROM Production.ProductSubcategory ps);

UPDATE dbo.DemoStagingProduct
SET ErrorMessage = 'Duplicate number in the import'
WHERE ErrorMessage IS NULL
  AND ProductNumber IN (SELECT s.ProductNumber FROM dbo.DemoStagingProduct s
                        GROUP BY s.ProductNumber
                        HAVING COUNT(*) > 1);

UPDATE dbo.DemoStagingProduct
SET ErrorMessage = 'Product already exists'
WHERE ErrorMessage IS NULL
  AND ProductNumber IN (SELECT p.ProductNumber FROM dbo.DemoProduct p);

-- STEP 5: Insert only the valid rows
BEGIN TRY
    BEGIN TRANSACTION;

    INSERT INTO dbo.DemoProduct (ProductNumber, Name, ListPrice, ProductSubcategoryID)
    SELECT ProductNumber, Name, ListPrice, ProductSubcategoryID
    FROM dbo.DemoStagingProduct
    WHERE ErrorMessage IS NULL;

    COMMIT TRANSACTION;
    PRINT 'Import finished.';
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0
        ROLLBACK TRANSACTION;
    PRINT 'Import failed, nothing was saved: ' + ERROR_MESSAGE();
END CATCH;

----------------- FINAL BUSINESS REPORT -----------------
-- STEP 6: Summary of the import
SELECT COUNT(*) AS LoadedRows,
       COUNT(CASE WHEN ErrorMessage IS NULL THEN 1 END) AS ImportedRows,
       COUNT(ErrorMessage) AS RejectedRows -- COUNT(column) ignores NULL
FROM dbo.DemoStagingProduct;

SELECT COUNT(*) AS ProductsAfterImport FROM dbo.DemoProduct; -- 504 old + 504 new

-- Rejected rows with the reason, ready to be sent back for correction
SELECT RowID, 
       ProductNumber, 
       Name, 
       ListPrice, 
       ErrorMessage
FROM dbo.DemoStagingProduct
WHERE ErrorMessage IS NOT NULL
ORDER BY RowID;

-- STEP 7: Clean up
DROP TABLE IF EXISTS dbo.DemoStagingProduct;
DROP TABLE IF EXISTS dbo.DemoProduct;

/* LOGIC EXPLANATION:
   1. STAGING TABLE: 
      A temporary stop for the input data. It has no rules, so one bad row 
      cannot stop the whole import.

   2. VALIDATION: 
      Each rule is a separate UPDATE that writes the reason. The condition 
      'ErrorMessage IS NULL' keeps the first reason that was found.

   3. DUPLICATES: 
      If a number appears twice, both rows are rejected, because we do not 
      know which one is correct.

   4. CONSTRAINTS ARE STILL NEEDED: 
      UNIQUE and CHECK on the final table are the last protection, in case 
      the validation misses something.

   5. TRANSACTION: 
      If the INSERT fails, ROLLBACK makes sure that the final table does not 
      stay partly filled.
*/
