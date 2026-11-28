-- Accepted rows + CountryName.
-- BROADCAST: copy the small lookup to every worker, so the big table is never shuffled.
-- LEFT JOIN: an unknown CountryCode keeps the row (CountryName = NULL) instead of dropping it.

CREATE OR REPLACE TEMP VIEW clean_transactions AS
SELECT /*+ BROADCAST(c) */
    t.InvoiceNo,
    t.StockCode,
    t.Description,
    t.Quantity,
    t.InvoiceDate,
    t.TransactionDate,
    t.UnitPrice,
    t.LineAmountGBP,
    t.CustomerID,
    t.CountryCode,
    c.CountryName,
    t.TransactionType
FROM parsed_transactions t
LEFT JOIN country_lookup c
    ON t.CountryCode = c.CountryCode
WHERE t.RejectReason IS NULL
