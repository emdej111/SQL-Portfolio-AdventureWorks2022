/*
===============================================================================
FILE NAME:    03-fn_CalculateTaxBasedOnRegion.sql
PROJECT:      AdventureWorks Financial Logic
AUTHOR:       emdej111 - Monika Jurak
DATE:         24-01-2026
DESCRIPTION:  Custom function for localized tax calculations based on country codes.
===============================================================================
1. GOAL:       Encapsulate tax logic in a reusable function for all financial reports.
2. TABLES:     None (Input driven calculation).
3. LOGIC:      - Create a FUNCTION that takes @BasePrice and @CountryCode.
               - Use a CASE statement to apply different tax rates.
               - Returns the calculated Total Price.
===============================================================================
*/

-- STEP 1: Explore which country codes the company uses
SELECT DISTINCT CountryRegionCode FROM Sales.SalesTerritory;

-- STEP 2: Remove the old version of the function, if it exists
DROP FUNCTION IF EXISTS dbo.fn_CalculateTaxBasedOnRegion;
GO

-- STEP 3: Create the function
-- NOTE: The tax rates are illustrative values for practice, not official tax rates
CREATE FUNCTION dbo.fn_CalculateTaxBasedOnRegion (@BasePrice MONEY, @CountryCode NVARCHAR(3))
RETURNS MONEY -- data type of the result
AS
BEGIN
    RETURN CASE 
               WHEN @CountryCode = 'US' THEN @BasePrice * 1.10
               WHEN @CountryCode = 'CA' THEN @BasePrice * 1.15
               WHEN @CountryCode = 'AU' THEN @BasePrice * 1.10
               WHEN @CountryCode = 'DE' THEN @BasePrice * 1.19
               WHEN @CountryCode = 'FR' THEN @BasePrice * 1.20
               WHEN @CountryCode = 'GB' THEN @BasePrice * 1.20
               ELSE NULL -- unknown country: no result is better than a wrong price
           END;
END;
GO

-- STEP 4: Test the function with simple values
SELECT dbo.fn_CalculateTaxBasedOnRegion(100, 'US') AS PriceUS, -- expected 110
       dbo.fn_CalculateTaxBasedOnRegion(100, 'DE') AS PriceDE, -- expected 119
       dbo.fn_CalculateTaxBasedOnRegion(100, 'XX') AS PriceUnknown; -- expected NULL

----------------- FINAL BUSINESS REPORT -----------------
-- STEP 5: Compare the final price of the same product in different countries
SELECT Name AS ProductName,
       ListPrice AS BasePrice,
       dbo.fn_CalculateTaxBasedOnRegion(ListPrice, 'US') AS PriceUS,
       dbo.fn_CalculateTaxBasedOnRegion(ListPrice, 'CA') AS PriceCA,
       dbo.fn_CalculateTaxBasedOnRegion(ListPrice, 'DE') AS PriceDE
FROM Production.Product
WHERE ListPrice > 0
ORDER BY ListPrice DESC;

/* LOGIC EXPLANATION:
   1. SCALAR FUNCTION: 
      A scalar function takes input values and returns exactly one value. That 
      is why it can be used in the SELECT list, just like ROUND() or LEN().

   2. PARAMETERS: 
      '@BasePrice' is the price without tax and '@CountryCode' decides which 
      tax rate is used. The function does not read any table.

   3. CASE: 
      Each country has its own rate. Multiplying by 1.19 returns the full price 
      with 19% tax included, not only the tax amount.

   4. UNKNOWN COUNTRY: 
      For a code that is not on the list the function returns NULL. Returning 
      the price without tax would hide the mistake.

   5. WHY A FUNCTION: 
      The rates are written in one place. If a rate changes, we change the 
      function and not every report that uses it.
*/
