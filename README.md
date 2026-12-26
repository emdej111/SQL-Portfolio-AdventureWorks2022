# AdventureWorks2022 SQL Portfolio

Comprehensive SQL portfolio featuring advanced analytical queries, CTEs, stored procedures, and database optimization techniques using the **AdventureWorks2022** dataset.

Welcome to my SQL development and analysis portfolio. This repository documents my journey from core SQL concepts to advanced database engineering and administration.

---

## Learning Path & Core Modules

### 01 - Foundations
* **Key Skills:** Data retrieval, Filtering (`WHERE`, `LIKE`, `IN`), Aggregations (`SUM`, `AVG`), and Joins.
* **Highlight:** `02-Employee-Tenure-Analysis.sql` - Comprehensive HR report calculating years of service using date functions.

### 02 - Advanced Filtering & Subqueries
* **Key Skills:** Nested Selects (Scalar & Multi-row), Existence Checks (`EXISTS`), and Set Operators (`UNION`, `EXCEPT`, `INTERSECT`).
* **Highlight:** `01-Top-Selling-Products-Per-Category.sql` - Identifying bestsellers using correlated subqueries.

### 03 - CTEs & Complex Logic
* **Key Skills:** Common Table Expressions (`WITH`), Window Functions (`RANK`, `ROW_NUMBER`, `OVER`), and Analytical Logic.
* **Highlight:** `01-Year-Over-Year-Sales-Growth.sql` - Multi-stage sales reporting comparing seasonal performance.

### 04 - Database Objects & Automation
* **Key Skills:** Views, Stored Procedures, and User-Defined Functions (UDFs).
* **Highlight:** `02-usp_GetCustomerOrderHistory.sql` - Parameterized procedures for dynamic business reporting.

### 05 - Performance & Optimization
* **Key Skills:** Execution Plan analysis, SARGability, Indexing strategies, and Batch processing.
* **Highlight:** `02-Index-Impact-Analysis.sql` - The same query measured without an index (800 logical reads), with a simple index (38) and with a covering index (2).
* **Measurements:** Raw `STATISTICS IO` output and execution plans are saved in `05-Performance-and-Optimization/measurements`.

### 06 - Data Integrity & Transactions
* **Key Skills:** Transaction Management (`BEGIN`, `COMMIT`, `ROLLBACK`), Error Handling (`TRY...CATCH`), Triggers, and Data Constraints.
* **Highlight:** `01-Safe-Price-Update-Transaction.sql` - Ensuring data consistency during batch updates.

---

## Environment & Tools
* **Database:** Microsoft SQL Server 2022 (Docker).
* **Dataset:** AdventureWorks2022.
* **Tools:** SQL Server Management Studio (SSMS), `sqlcmd`, Git.
* **Data safety:** Original AdventureWorks tables are only read. Scripts that change data work on copies or on their own tables (`Demo...` and `Lab...`). Module 04 leaves its objects in the database, and modules 05 and 06 clean up after themselves.

---

## Lab Exercises
Each module contains a `/lab` directory with 20 to 120 practice tasks, **330 SQL challenges** in total:

| Module | Tasks |
|---|---|
| 01 - Foundations | 180 (two files: 60 + 120) |
| 02 - Advanced Filtering & Subqueries | 40 |
| 03 - CTEs & Complex Logic | 40 |
| 04 - Database Objects & Automation | 30 |
| 05 - Performance & Optimization | 20 |
| 06 - Data Integrity & Transactions | 20 |

## My other repositories

- [SQL-Portfolio-AdventureWorks2022](https://github.com/emdej111/SQL-Portfolio-AdventureWorks2022) - working with someone else's database **(this one)**
- [Database-Design-Mastery](https://github.com/emdej111/Database-Design-Mastery) - designing my own
- [SmartInventory-Operations](https://github.com/emdej111/SmartInventory-Operations) - keeping it running in production
- [Oracle-to-SQLServer-Migration](https://github.com/emdej111/Oracle-to-SQLServer-Migration) - migrating between two databases
