# Retail Transactions Pipeline (PySpark)

A local PySpark batch pipeline that cleans retail transaction data, separates rejected records, and produces two reports: the top 5 countries by quantity sold and a daily summary per country.

All business rules are written in **Spark SQL** (`src/retail_pipeline/sql/`). Python only handles the plumbing: start Spark, read the files, run the SQL, write the outputs.

![Pipeline workflow: Bronze, Silver, Gold](images/pipeline_workflow.png)

---

## How to run

**Requirements**
- Java 17 (Spark 4 needs a full JDK; on macOS: `brew install openjdk@17`)
- Python 3 (tested with Python 3.14.2)

**Setup (once)**
```bash
python3 -m venv .venv
.venv/bin/pip install -r requirements.txt
```

**Run the pipeline**
```bash
./run.sh
```
It takes about 40 seconds on a laptop. It reads `data/input/`, writes everything to `output/`, and prints the row counts at the end.

`JAVA_HOME` defaults to the Homebrew JDK 17 path (`src/retail_pipeline/config.py`). On another machine, set `JAVA_HOME` first; an existing value always takes priority.

---

## Project structure

```
├── run.sh                          one-command run
├── requirements.txt                pinned Python packages
├── images/                         pipeline workflow diagram
├── data/input/                     Retail.xlsx, country_lookup.xlsx (source files)
├── src/retail_pipeline/
│   ├── main.py                     pipeline order: convert → load → SQL → write
│   ├── config.py                   paths and Java location
│   ├── spark_session.py            Spark settings
│   ├── schemas.py                  explicit read schemas
│   ├── excel_to_csv.py             Excel → CSV (Spark cannot read .xlsx)
│   └── sql/
│       ├── 01_country_lookup.sql
│       ├── 02_parsed_transactions.sql
│       ├── 03_clean_transactions.sql
│       ├── 04_rejected_transactions.sql
│       ├── 05_top_countries.sql
│       └── 06_daily_country_summary.sql
└── output/
    ├── clean_transactions/         Parquet
    ├── rejected_transactions/      Parquet
    ├── top_countries/              Parquet
    ├── daily_country_summary/      Parquet
    └── samples/                    CSV samples + OUTPUT_SCHEMAS.md
```

---

## Pipeline steps

| Step | What it does | Where |
|---|---|---|
| 1 | Convert both Excel files to CSV, values unchanged | `excel_to_csv.py` |
| 2 | Read the CSVs with an explicit schema (all text), register them as tables | `main.py`, `schemas.py` |
| 3 | Country lookup: split `"1,United Kingdom"` into code + name, remove duplicates | `01_country_lookup.sql` |
| 4 | Trim and uppercase, convert types, compute `LineAmountGBP`, set `RejectReason` and `TransactionType` | `02_parsed_transactions.sql` |
| 5 | Split into clean (with `CountryName`) and rejected | `03_…`, `04_…` |
| 6 | Reports: top 5 countries, daily country summary | `05_…`, `06_…` |
| 7 | Write all four outputs as Parquet (overwrite), plus CSV samples and schemas | `main.py` |

### Reject rules
A record can fail several rules; `RejectReason` lists all of them, separated by `; `.

| RejectReason | Rule | Source |
|---|---|---|
| `ZERO_QUANTITY` | Quantity = 0 | assignment |
| `INVALID_CUSTOMER_ID` | CustomerID is not blank but is not an integer | assignment |
| `CANCELLED_INVOICE_POSITIVE_QTY` | InvoiceNo starts with `C` and Quantity > 0 | assignment |
| `NON_POSITIVE_UNIT_PRICE` | UnitPrice ≤ 0 | assignment |
| `INVALID_QUANTITY` / `INVALID_UNIT_PRICE` / `INVALID_INVOICE_DATE` / `INVALID_COUNTRY_CODE` | value missing or not readable | added: without them a row would produce a NULL amount or date |

A blank CustomerID stays `NULL` and is **not** rejected.

### Transaction types
- `SALE`: Quantity > 0 and InvoiceNo does not start with `C`
- `RETURN`: Quantity < 0 (any invoice prefix); `LineAmountGBP` stays negative

---

## Outputs

| Output | Rows | Contents |
|---|---|---|
| `clean_transactions` | 307,299 | accepted records with typed fields, `LineAmountGBP`, `TransactionDate`, `TransactionType`, `CountryName` |
| `rejected_transactions` | 1,026 | rejected records with the original values as text, plus `RejectReason` |
| `top_countries` | 5 | `CountryCode`, `CountryName`, `TotalQuantitySold` |
| `daily_country_summary` | 1,545 | one row per date and country, with sales, returns, net revenue and invoice counts |

Column names and types are in [`output/samples/OUTPUT_SCHEMAS.md`](output/samples/OUTPUT_SCHEMAS.md). The first rows of each output are in `output/samples/*.csv`.

**Top 5 countries by quantity sold (SALE only)**

| CountryCode | CountryName | TotalQuantitySold |
|---|---|---|
| 1 | United Kingdom | 2,533,110 |
| 4 | Netherlands | 200,361 |
| 7 | EIRE | 147,173 |
| 5 | Germany | 119,261 |
| 2 | France | 112,103 |

**Reconciliation:** 308,325 input rows = 307,299 clean + 1,026 rejected. Total `NetRevenueGBP` in the daily summary equals total `LineAmountGBP` in the clean data (£5,976,988.5130).

---

## Design decisions

**Read as text first, convert in SQL.** The files are read with an explicit schema where every column is text, and `try_cast` then converts the values. If CustomerID were read directly as an integer, Spark would turn `"abc"` into `NULL`, and an invalid ID would look the same as a missing one. Reading as text keeps that difference, which is what the `INVALID_CUSTOMER_ID` rule needs.

**`try_cast` for transactions, `CAST` for reference data.** A bad value in a transaction becomes `NULL` and the row is rejected with a reason, so the job continues. A bad country code in the lookup table stops the job, because broken reference data should be fixed, not skipped.

**Decimal for money.** `UnitPrice` and `LineAmountGBP` are `DECIMAL(18,4)`, so amounts are exact (`6 × 2.55 = 15.30`, never `15.299999`).

**Timestamp without time zone.** `InvoiceDate` is `TIMESTAMP_NTZ` and the session time zone is UTC, so a transaction can never move to a different calendar day.

**Broadcast join for country names.** The lookup has 39 rows and the transactions could be tens of millions. `/*+ BROADCAST(c) */` copies the lookup to every worker, so the large table is never shuffled for the join. The execution plan confirms a `BroadcastHashJoin`. It is a `LEFT JOIN`, so an unknown country code keeps the row instead of dropping it.

**Cache once, reuse four times.** `parsed_transactions` is cached because the clean output, the rejected output and both reports read from it. Without the cache, Spark would read and parse the CSV again for each one.

**Parquet, overwritten on every run.** Parquet keeps the decimal, date and timestamp types and is compressed (307k rows take 2.8 MB). `mode("overwrite")` replaces the previous output, so running the pipeline twice gives identical results with no appended copies (verified). The two small reports are written as one file each with `coalesce(1)`; the large outputs keep their parallel files.

**Excel converted at the edge.** Spark has no built-in Excel reader. A small streaming step converts the workbooks to CSV, and Spark does all the processing. With production data arriving as CSV or Parquet, this step would be removed. Quote characters inside descriptions are doubled in the CSV, so the reader uses `escape='"'`.

**Scales without changes.** Only built-in SQL functions (no Python row-by-row code), no collecting data into the driver (except the 20-row samples), one cache, one broadcast, and two aggregations.

---

## Data findings

| Finding | Handling |
|---|---|
| Country code 35 (USA) appears twice in the lookup | Removed with `DISTINCT`; the pipeline stops if a code ever has two different names, because the join would otherwise double that country's rows |
| 1,026 rows with UnitPrice ≤ 0 | Rejected (`NON_POSITIVE_UNIT_PRICE`) |
| 570 negative quantities on non-`C` invoices | All have price 0 (stock adjustments, description `?` or empty), so they are rejected, not counted as returns |
| Invoice `A563185` "Adjust bad debt" (£11,062.06) | Counted as a SALE, as the rules require; worth a business decision |
| 3,213 exact duplicate rows | Kept, because the assignment does not ask for deduplication |
| 63,395 blank CustomerIDs | Kept as `NULL` |
| 526 descriptions containing `"` | Read correctly with `escape='"'` |

---

## At production scale
- Partition `clean_transactions` by `TransactionDate`, so queries for a date range only read those folders.
- Use Delta Lake or Iceberg so an overwrite is atomic. A crash mid-write would then never leave an empty output.
- Run from a scheduler (e.g. Airflow) and alert when the reject rate changes sharply.
- Load only new data each run instead of reprocessing everything.
