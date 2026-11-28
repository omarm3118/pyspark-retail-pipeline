# Output schemas

## clean_transactions

| Column | Type |
|---|---|
| InvoiceNo | string |
| StockCode | string |
| Description | string |
| Quantity | int |
| InvoiceDate | timestamp_ntz |
| TransactionDate | date |
| UnitPrice | decimal(18,4) |
| LineAmountGBP | decimal(18,4) |
| CustomerID | int |
| CountryCode | int |
| CountryName | string |
| TransactionType | string |

## rejected_transactions

| Column | Type |
|---|---|
| InvoiceNo | string |
| StockCode | string |
| Description | string |
| Quantity | string |
| InvoiceDate | string |
| UnitPrice | string |
| CustomerID | string |
| CountryCode | string |
| RejectReason | string |

## top_countries

| Column | Type |
|---|---|
| CountryCode | int |
| CountryName | string |
| TotalQuantitySold | bigint |

## daily_country_summary

| Column | Type |
|---|---|
| TransactionDate | date |
| CountryCode | int |
| CountryName | string |
| SalesRevenueGBP | decimal(28,4) |
| ReturnAmountGBP | decimal(28,4) |
| NetRevenueGBP | decimal(29,4) |
| SalesInvoiceCount | bigint |
| ReturnInvoiceCount | bigint |
