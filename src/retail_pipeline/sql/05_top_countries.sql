-- Top 5 countries by quantity sold (SALE rows only).
-- Tie-break: lower CountryCode first.

CREATE OR REPLACE TEMP VIEW top_countries AS
SELECT
    CountryCode,
    CountryName,
    SUM(Quantity) AS TotalQuantitySold
FROM clean_transactions
WHERE TransactionType = 'SALE'
GROUP BY CountryCode, CountryName
ORDER BY TotalQuantitySold DESC, CountryCode ASC
LIMIT 5
