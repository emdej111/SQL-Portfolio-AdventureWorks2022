/*
===============================================================================
FILE NAME:    02-Audit-Log-Trigger-Implementation.sql
PROJECT:      AdventureWorks HR Audit
AUTHOR:       emdej111 - Monika Jurak
DATE:         26-12-2026
DESCRIPTION:  Tracking changes to sensitive tables using triggers.
===============================================================================
1. GOAL:       Automatically save the old and the new pay rate for every change.
2. TABLES:     dbo.DemoEmployeePay (copy of HumanResources.EmployeePayHistory), 
               dbo.DemoPayAudit (new audit table).
3. LOGIC:      - Create an audit table.
               - Create an AFTER UPDATE trigger that compares the 'deleted' (old) 
                 and 'inserted' (new) rows.
               - Test it with one row, many rows and a cancelled transaction.
===============================================================================
*/

-- STEP 1: Create a copy of the pay table and an empty audit table
DROP TABLE IF EXISTS dbo.DemoEmployeePay; -- the trigger is dropped together with its table
DROP TABLE IF EXISTS dbo.DemoPayAudit;

SELECT * INTO dbo.DemoEmployeePay FROM HumanResources.EmployeePayHistory;

CREATE TABLE dbo.DemoPayAudit (
    AuditID INT IDENTITY(1,1) PRIMARY KEY,
    BusinessEntityID INT NOT NULL,
    OldRate MONEY NOT NULL,
    NewRate MONEY NOT NULL,
    ChangedBy NVARCHAR(128) DEFAULT SUSER_SNAME(), -- login of the user who made the change
    ChangedAt DATETIME DEFAULT GETDATE()
);
GO

-- STEP 2: Create the trigger
CREATE TRIGGER dbo.trg_DemoEmployeePay_Audit
ON dbo.DemoEmployeePay
AFTER UPDATE
AS
INSERT INTO dbo.DemoPayAudit (BusinessEntityID, OldRate, NewRate)
SELECT i.BusinessEntityID,
       d.Rate,
       i.Rate
FROM inserted i -- rows after the change
JOIN deleted d  -- the same rows before the change
    ON i.BusinessEntityID = d.BusinessEntityID 
    AND i.RateChangeDate = d.RateChangeDate -- one employee can have more pay records
WHERE i.Rate <> d.Rate; -- save only real changes
GO

-- STEP 3: Test 1 - change the rate of one employee (expected: 1 audit row)
UPDATE dbo.DemoEmployeePay
SET Rate = 130.00
WHERE BusinessEntityID = 1;

SELECT * FROM dbo.DemoPayAudit;

-- STEP 4: Test 2 - change many rows with one statement (expected: one audit row for each changed row)
SELECT COUNT(*) AS RowsToChange FROM dbo.DemoEmployeePay WHERE Rate < 10;

UPDATE dbo.DemoEmployeePay
SET Rate = Rate + 1
WHERE Rate < 10;

SELECT COUNT(*) AS AuditRows FROM dbo.DemoPayAudit; -- 1 row from Test 1 + the rows from Test 2

-- STEP 5: Test 3 - an update that does not change the rate (expected: no new audit rows)
UPDATE dbo.DemoEmployeePay
SET Rate = Rate
WHERE BusinessEntityID = 1;

SELECT COUNT(*) AS AuditRows FROM dbo.DemoPayAudit;

-- STEP 6: Test 4 - a cancelled transaction (expected: no new audit rows)
BEGIN TRANSACTION;
    UPDATE dbo.DemoEmployeePay
    SET Rate = 200.00
    WHERE BusinessEntityID = 1;
ROLLBACK TRANSACTION;

SELECT COUNT(*) AS AuditRows FROM dbo.DemoPayAudit;

----------------- FINAL BUSINESS REPORT -----------------
-- STEP 7: Who changed which pay rate, and by how much
SELECT CONCAT(p.FirstName, ' ', p.LastName) AS EmployeeName,
       a.OldRate,
       a.NewRate,
       a.NewRate - a.OldRate AS RateDifference,
       a.ChangedBy,
       CONVERT(varchar(10), a.ChangedAt, 104) AS ChangeDate
FROM dbo.DemoPayAudit a
JOIN Person.Person p 
    ON a.BusinessEntityID = p.BusinessEntityID
ORDER BY RateDifference DESC, EmployeeName;

-- STEP 8: Clean up
DROP TABLE IF EXISTS dbo.DemoEmployeePay;
DROP TABLE IF EXISTS dbo.DemoPayAudit;

/* LOGIC EXPLANATION:
   1. TRIGGER: 
      A trigger is code that SQL Server runs automatically after a change in 
      the table. Nobody can forget to write into the audit table.

   2. INSERTED AND DELETED: 
      These two special tables exist only inside the trigger. 'deleted' has the 
      rows before the UPDATE and 'inserted' has the same rows after it.

   3. MANY ROWS AT ONCE: 
      A trigger runs once per statement, not once per row. That is why it uses 
      INSERT...SELECT with a JOIN. Saving the values into variables would record 
      only one of the changed rows.

   4. ROLLBACK: 
      The trigger is a part of the same transaction as the UPDATE. If the UPDATE 
      is cancelled, the audit row is cancelled too.

   5. LIMITATION: 
      This trigger records only UPDATE. New and deleted rows would need 
      AFTER INSERT and AFTER DELETE.
*/
