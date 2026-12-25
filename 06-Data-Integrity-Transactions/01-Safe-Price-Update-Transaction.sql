/*
===============================================================================
FILE NAME:    01-Safe-Price-Update-Transaction.sql
PROJECT:      AdventureWorks Pricing Management
AUTHOR:       emdej111 - Monika Jurak
DATE:         26-12-2026
DESCRIPTION:  Bulk price updates with automatic rollback on error.
===============================================================================
1. GOAL:       Raise prices for two categories so that either both change or none.
2. TABLES:     dbo.DemoProduct (copy of Production.Product), 
               Production.ProductSubcategory.
3. LOGIC:      - Work on a copy, so the original prices are never changed.
               - Put both UPDATE statements into one transaction.
               - Use TRY...CATCH to run ROLLBACK if anything fails.
===============================================================================
*/

-- STEP 1: Create a copy of the product table
DROP TABLE IF EXISTS dbo.DemoProduct;
SELECT * INTO dbo.DemoProduct FROM Production.Product;

-- STEP 2: Add a business rule: no product may cost more than 4000
ALTER TABLE dbo.DemoProduct 
ADD CONSTRAINT CK_DemoProduct_MaxPrice CHECK (ListPrice <= 4000);

-- STEP 3: Check the prices before the update (category 1 = Bikes, 4 = Accessories)
SELECT ps.ProductCategoryID,
       ROUND(AVG(p.ListPrice), 2) AS AvgPrice,
       MAX(p.ListPrice) AS MaxPrice
FROM dbo.DemoProduct p
JOIN Production.ProductSubcategory ps 
    ON p.ProductSubcategoryID = ps.ProductSubcategoryID
WHERE ps.ProductCategoryID IN (1, 4)
GROUP BY ps.ProductCategoryID;

-- STEP 4: First price update (+10%), everything is valid
BEGIN TRY
    BEGIN TRANSACTION;

    UPDATE dbo.DemoProduct
    SET ListPrice = ListPrice * 1.10
    WHERE ProductSubcategoryID IN (SELECT ps.ProductSubcategoryID FROM Production.ProductSubcategory ps 
                                   WHERE ps.ProductCategoryID = 4);

    UPDATE dbo.DemoProduct
    SET ListPrice = ListPrice * 1.10
    WHERE ProductSubcategoryID IN (SELECT ps.ProductSubcategoryID FROM Production.ProductSubcategory ps 
                                   WHERE ps.ProductCategoryID = 1);

    COMMIT TRANSACTION; -- both updates are saved together
    PRINT 'First update: prices were saved.';
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 -- is there an open transaction?
        ROLLBACK TRANSACTION;
    PRINT 'First update failed: ' + ERROR_MESSAGE();
END CATCH;

SELECT ps.ProductCategoryID,
       ROUND(AVG(p.ListPrice), 2) AS AvgPrice,
       MAX(p.ListPrice) AS MaxPrice
FROM dbo.DemoProduct p
JOIN Production.ProductSubcategory ps 
    ON p.ProductSubcategoryID = ps.ProductSubcategoryID
WHERE ps.ProductCategoryID IN (1, 4)
GROUP BY ps.ProductCategoryID;

-- STEP 5: Second price update (+10%), now the most expensive bikes go over 4000
BEGIN TRY
    BEGIN TRANSACTION;

    UPDATE dbo.DemoProduct -- Accessories: this statement succeeds
    SET ListPrice = ListPrice * 1.10
    WHERE ProductSubcategoryID IN (SELECT ps.ProductSubcategoryID FROM Production.ProductSubcategory ps 
                                   WHERE ps.ProductCategoryID = 4);

    UPDATE dbo.DemoProduct -- Bikes: this statement breaks the CHECK constraint
    SET ListPrice = ListPrice * 1.10
    WHERE ProductSubcategoryID IN (SELECT ps.ProductSubcategoryID FROM Production.ProductSubcategory ps 
                                   WHERE ps.ProductCategoryID = 1);

    COMMIT TRANSACTION; -- never reached
    PRINT 'Second update: prices were saved.';
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0
        ROLLBACK TRANSACTION; -- cancels the Accessories update too
    PRINT 'Second update failed: ' + ERROR_MESSAGE();
END CATCH;

----------------- FINAL BUSINESS REPORT -----------------
-- STEP 6: The prices are the same as after STEP 4, so nothing was half-updated
SELECT ps.ProductCategoryID,
       ROUND(AVG(p.ListPrice), 2) AS AvgPrice,
       MAX(p.ListPrice) AS MaxPrice
FROM dbo.DemoProduct p
JOIN Production.ProductSubcategory ps 
    ON p.ProductSubcategoryID = ps.ProductSubcategoryID
WHERE ps.ProductCategoryID IN (1, 4)
GROUP BY ps.ProductCategoryID;

-- STEP 7: Clean up
DROP TABLE IF EXISTS dbo.DemoProduct;

/* LOGIC EXPLANATION:
   1. TRANSACTION: 
      Everything between BEGIN TRANSACTION and COMMIT is one unit. Either all 
      changes are saved, or none of them.

   2. TRY...CATCH: 
      If a statement in TRY fails, SQL Server skips the rest of the TRY block 
      and continues in CATCH. That is why COMMIT is the last statement in TRY.

   3. ROLLBACK: 
      In STEP 5 the Accessories update was successful, but the Bikes update 
      failed. ROLLBACK cancels both, so the price list stays consistent.

   4. @@TRANCOUNT: 
      Shows how many transactions are open. We check it because ROLLBACK 
      without an open transaction would cause a new error.

   5. CHECK CONSTRAINT: 
      The rule is saved in the table, so it is valid for every UPDATE and 
      INSERT, no matter who writes the script.
*/
