/*
===============================================================================
FILE NAME:    01-vw_ExecutiveSalesDashboard.sql
PROJECT:      AdventureWorks Business Intelligence
AUTHOR:       emdej111 - Monika Jurak
DATE:         24-01-2026
DESCRIPTION:  A high-level view summarizing annual sales performance per region.
===============================================================================
1. GOAL:       Provide a simplified "One-Stop-Shop" for executive reporting.
2. TABLES:     Sales.SalesOrderHeader, Sales.SalesTerritory, Person.CountryRegion.
3. LOGIC:      - Create a VIEW that aggregates TotalDue, TaxAmt, and Freight.
               - Group data by Year and Country Name.
               - This object abstracts the complexity of joins from end-users.
===============================================================================
*/

-- STEP 1: Explore the tables
SELECT * FROM Sales.SalesOrderHeader;
SELECT * FROM Sales.SalesTerritory;
SELECT * FROM Person.CountryRegion;

-- STEP 2: Remove the old version of the view, if it exists
DROP VIEW IF EXISTS dbo.vw_ExecutiveSalesDashboard;
GO -- ends the batch, because CREATE VIEW must be the first statement in its batch

-- STEP 3: Create the view
CREATE VIEW dbo.vw_ExecutiveSalesDashboard AS
SELECT YEAR(soh.OrderDate) AS SalesYear,
       cr.Name AS CountryName,
       SUM(soh.TotalDue) AS TotalRevenue, -- TotalDue already includes tax and freight
       SUM(soh.TaxAmt) AS TotalTax,
       SUM(soh.Freight) AS TotalFreight
FROM Sales.SalesOrderHeader soh
JOIN Sales.SalesTerritory st 
    ON soh.TerritoryID = st.TerritoryID
JOIN Person.CountryRegion cr 
    ON st.CountryRegionCode = cr.CountryRegionCode
GROUP BY YEAR(soh.OrderDate), cr.Name;
GO

----------------- FINAL BUSINESS REPORT -----------------
-- STEP 4: Use the view like a regular table (the user does not need to know the joins)
SELECT SalesYear,
       CountryName,
       ROUND(TotalRevenue, 2) AS TotalRevenue,
       ROUND(TotalTax, 2) AS TotalTax,
       ROUND(TotalFreight, 2) AS TotalFreight
FROM dbo.vw_ExecutiveSalesDashboard
ORDER BY SalesYear, TotalRevenue DESC; -- sorting belongs here, a view does not keep an order

-- STEP 5: Check that the joins did not lose or duplicate orders (both totals must match)
SELECT SUM(TotalRevenue) AS RevenueFromView FROM dbo.vw_ExecutiveSalesDashboard;
SELECT SUM(TotalDue) AS RevenueFromTable FROM Sales.SalesOrderHeader;

/* LOGIC EXPLANATION:
   1. VIEW: 
      A view is a saved SELECT statement with a name. It does not store any 
      data, so every time we query it, SQL Server reads the original tables.

   2. JOIN: 
      'SalesOrderHeader' only knows the TerritoryID. 'SalesTerritory' gives the 
      country code and 'CountryRegion' gives the full country name.

   3. GROUP BY: 
      One row is one combination of year and country. The USA has five sales 
      territories, but they are all summed into one country.

   4. NO ORDER BY INSIDE THE VIEW: 
      SQL Server does not allow ORDER BY in a view (without TOP), so the sorting 
      is done in the query that uses the view.

   5. DATA NOTE: 
      Orders start on 31.05.2011 and end on 30.06.2014, so 2011 and 2014 are 
      not full years and should not be compared directly with 2012 and 2013.
*/
