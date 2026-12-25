# Measurements - raw output

Raw output of `SET STATISTICS IO, TIME ON` and the actual execution plans. The numbers in the `MY MEASUREMENTS` blocks of this module were copied from these files.

* **Measured on:** 26-12-2026
* **Server:** Microsoft SQL Server 2022 (RTM-CU28-GDR) 16.0.4335.5, Developer Edition, Linux (Docker)
* **Tool:** `sqlcmd`, with `SET STATISTICS XML ON` for the actual plans

### How to read the files:
* **Logical reads:** lines that start with `Table '...'`.
* **Operator:** `PhysicalOp` in the `<ShowPlanXML>` lines. A Key Lookup is saved in XML as `Clustered Index Seek` with `Lookup="1"`.
* **Estimated and actual rows:** `EstimateRows` and `ActualRows` in the same plan.
* **Log bytes (file 04):** the number under the `UPDATE` statement. In batches, the first number is the first ID of the batch.

### Notes:
* `QUOTED_IDENTIFIER` had to be ON for lab task 14. `sqlcmd` has it OFF by default, and then SQL Server cannot use the index on the computed column `AccountNumber`. SSMS has it ON by default.
* The rows returned by the queries were removed from the lab file, because they had more than 20 MB. The statistics and the plans were not changed.
* Logical reads were the same in every run. Time and log bytes change a little from run to run.

### Directory Contents:
1. **01-Query-Refactoring-Optimization.txt**
2. **02-Index-Impact-Analysis.txt**
3. **03-Temp-Table-vs-Table-Variable.txt**
4. **04-Batch-Processing-Strategy.txt**
5. **05-Performance-and-Optimization-lab.txt**
