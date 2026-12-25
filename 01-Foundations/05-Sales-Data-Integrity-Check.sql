/*
===============================================================================
FILE NAME:    05-Sales-Data-Integrity-Check.sql
PROJECT:      AdventureWorks Data Quality Audit
AUTHOR:       emdej111 - Monika Jurak
DATE:         17-01-2026
DESCRIPTION:  Identifying missing sales representative assignments in store orders.
===============================================================================
1. GOAL:       Find store orders (OnlineOrderFlag = 0) missing a SalesPersonID.
2. TABLES:     Sales.SalesOrderHeader.
3. LOGIC:      Filtering for NULL values in critical relational columns.
===============================================================================
*/

-- Step 1: Count NULLs vs Non-NULLs in SalesPersonID
-- Use COUNT(*) to count total rows, including NULLs, instead of specific column values
SELECT COUNT(*) FROM Sales.SalesOrderHeader WHERE SalesPersonID IS NULL; -- 27659
-- Result: 27,659 (Represents all Online orders + potential data entry errors)

-- Count rows where a Sales Representative is assigned
SELECT COUNT(*) FROM Sales.SalesOrderHeader WHERE SalesPersonID IS NOT NULL; -- 3806
-- Result: 3,806 (Represents orders successfully linked to a salesperson)

----------------- FINAL BUSINESS REPORT -----------------
-- Hint: WHERE SalesPersonID IS NULL AND OnlineOrderFlag = 0
SELECT SalesOrderID, 
       OrderDate, 
       CustomerID, 
       SalesPersonID,    -- This will be NULL in results
       OnlineOrderFlag,  -- This will be 0 (Store Order)
       TotalDue
FROM Sales.SalesOrderHeader
WHERE SalesPersonID IS NULL     
  AND OnlineOrderFlag = 0        
ORDER BY TotalDue DESC;          

/* LOGIC EXPLANATION:
   1. DATA QUALITY AUDIT: 
      Focused on the 'Sales.SalesOrderHeader' table to check whether any store 
      order is missing the sales representative who should be responsible for it.

   2. HANDLING UNKNOWN DATA (IS NULL): 
      Used the 'IS NULL' operator to catch orders without a SalesPersonID. 
      Standard comparison operators (=) cannot detect NULLs because NULL 
      represents an absence of value.

   3. SEPARATING EXPECTED NULLS FROM ERRORS: 
      A missing SalesPersonID is normal for online orders, because no sales 
      representative is involved. Adding 'OnlineOrderFlag = 0' with AND keeps 
      only store orders, where a NULL would be a real data entry error.

   4. RESULT: 
      The report returns 0 rows. All 27,659 NULLs belong to online orders and 
      all 3,806 store orders have a sales representative, so the data is clean.

   5. SORTING FOR PRIORITY: 
      Ordered by 'TotalDue' in descending order, so if errors ever appear, 
      the most valuable orders are reviewed first.
*/
