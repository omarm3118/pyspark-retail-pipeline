-- One row per TransactionDate + CountryCode present in the accepted transactions.
-- Returns are stored negative, so ReturnAmountGBP uses ABS to report a positive amount.

CREATE OR REPLACE TEMP VIEW daily_country_summary AS
WITH daily AS (
    SELECT
        TransactionDate,
        CountryCode,
        CountryName,
        COALESCE(SUM(LineAmountGBP) FILTER (WHERE TransactionType = 'SALE'), 0)        AS SalesRevenueGBP,
        ABS(COALESCE(SUM(LineAmountGBP) FILTER (WHERE TransactionType = 'RETURN'), 0)) AS ReturnAmountGBP,
        COUNT(DISTINCT InvoiceNo) FILTER (WHERE TransactionType = 'SALE')               AS SalesInvoiceCount,
        COUNT(DISTINCT InvoiceNo) FILTER (WHERE TransactionType = 'RETURN')             AS ReturnInvoiceCount
    FROM clean_transactions
    GROUP BY TransactionDate, CountryCode, CountryName
)
SELECT
    TransactionDate,
    CountryCode,
    CountryName,
    SalesRevenueGBP,
    ReturnAmountGBP,
    SalesRevenueGBP - ReturnAmountGBP AS NetRevenueGBP,
    SalesInvoiceCount,
    ReturnInvoiceCount
FROM daily
