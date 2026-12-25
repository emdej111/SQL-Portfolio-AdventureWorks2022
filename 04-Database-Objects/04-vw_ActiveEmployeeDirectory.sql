/*
===============================================================================
FILE NAME:    04-vw_ActiveEmployeeDirectory.sql
PROJECT:      AdventureWorks Security & Compliance
AUTHOR:       emdej111 - Monika Jurak
DATE:         24-01-2026
DESCRIPTION:  Security-focused view limiting exposure of sensitive HR data.
===============================================================================
1. GOAL:       Provide a public directory of current staff for internal use.
2. TABLES:     HumanResources.Employee, Person.Person, HumanResources.Department,
               HumanResources.EmployeeDepartmentHistory.
3. LOGIC:      - Join name, job title, and department.
               - Filter only for current employees (CurrentFlag = 1).
               - Exclude sensitive columns (SSN, BirthDate, PayRate).
===============================================================================
*/

-- STEP 1: Explore the tables
SELECT * FROM HumanResources.Employee;
SELECT * FROM Person.Person;
SELECT * FROM HumanResources.Department;
SELECT * FROM HumanResources.EmployeeDepartmentHistory;

-- STEP 2: Remove the old version of the view, if it exists
DROP VIEW IF EXISTS dbo.vw_ActiveEmployeeDirectory;
GO

-- STEP 3: Create the view, only with columns that everyone is allowed to see
CREATE VIEW dbo.vw_ActiveEmployeeDirectory AS
SELECT e.BusinessEntityID AS EmployeeID,
       CONCAT(p.FirstName, ' ', p.LastName) AS FullName,
       e.JobTitle,
       d.Name AS DepartmentName
FROM HumanResources.Employee e
JOIN Person.Person p 
    ON e.BusinessEntityID = p.BusinessEntityID
JOIN HumanResources.EmployeeDepartmentHistory edh 
    ON e.BusinessEntityID = edh.BusinessEntityID
JOIN HumanResources.Department d 
    ON edh.DepartmentID = d.DepartmentID
WHERE e.CurrentFlag = 1 -- only people who still work here
  AND edh.EndDate IS NULL; -- only their current department
GO

----------------- FINAL BUSINESS REPORT -----------------
-- STEP 4: Use the view as a company directory
SELECT EmployeeID,
       FullName,
       JobTitle,
       DepartmentName
FROM dbo.vw_ActiveEmployeeDirectory
ORDER BY DepartmentName, FullName;

-- STEP 5: Check that every active employee is listed exactly once (both counts must match)
SELECT COUNT(*) AS EmployeesInView FROM dbo.vw_ActiveEmployeeDirectory;
SELECT COUNT(*) AS ActiveEmployees FROM HumanResources.Employee WHERE CurrentFlag = 1;

/* LOGIC EXPLANATION:
   1. SECURITY: 
      The view shows only the columns that are safe to share. NationalIDNumber 
      (SSN) and BirthDate stay in 'HumanResources.Employee', and the pay rate 
      stays in 'HumanResources.EmployeePayHistory'.

   2. LIMITATION: 
      A view alone does not protect the data. Users must also get permission 
      only on the view, and not on the original tables.

   3. JOIN: 
      'Employee' does not contain the department. 'EmployeeDepartmentHistory' is 
      the table that connects employees with 'Department'.

   4. TWO FILTERS: 
      'CurrentFlag = 1' keeps only active employees. 'EndDate IS NULL' keeps 
      only the current department, otherwise a person who changed departments 
      would be listed more than once.
*/
