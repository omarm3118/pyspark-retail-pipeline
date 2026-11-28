-- One row per input row: cleaned text, typed values, RejectReason, TransactionType.
-- try_cast returns NULL for bad values instead of stopping the job.

CREATE OR REPLACE TEMP VIEW parsed_transactions AS

WITH typed AS (
    SELECT
        UPPER(TRIM(InvoiceNo))                        AS InvoiceNo,
        UPPER(TRIM(StockCode))                        AS StockCode,
        Description,
        try_cast(TRIM(Quantity)    AS INT)            AS Quantity,
        try_cast(TRIM(InvoiceDate) AS TIMESTAMP_NTZ)  AS InvoiceDate,
        try_cast(TRIM(UnitPrice)   AS DECIMAL(18,4))  AS UnitPrice,
        try_cast(TRIM(CustomerID)  AS INT)            AS CustomerID,
        try_cast(TRIM(CountryCode) AS INT)            AS CountryCode,
        Quantity    AS RawQuantity,
        InvoiceDate AS RawInvoiceDate,
        UnitPrice   AS RawUnitPrice,
        CustomerID  AS RawCustomerID,
        CountryCode AS RawCountryCode
    FROM raw_transactions
),

with_reasons AS (
    SELECT
        *,
        concat_ws('; ',
            -- rules from the spec
            CASE WHEN Quantity = 0                         THEN 'ZERO_QUANTITY' END,
            CASE WHEN TRIM(RawCustomerID) <> ''
                  AND CustomerID IS NULL                   THEN 'INVALID_CUSTOMER_ID' END,
            CASE WHEN InvoiceNo LIKE 'C%' AND Quantity > 0 THEN 'CANCELLED_INVOICE_POSITIVE_QTY' END,
            CASE WHEN UnitPrice <= 0                       THEN 'NON_POSITIVE_UNIT_PRICE' END,
            -- extra rules (not in the spec): value missing or unreadable
            CASE WHEN Quantity    IS NULL THEN 'INVALID_QUANTITY' END,
            CASE WHEN UnitPrice   IS NULL THEN 'INVALID_UNIT_PRICE' END,
            CASE WHEN InvoiceDate IS NULL THEN 'INVALID_INVOICE_DATE' END,
            CASE WHEN CountryCode IS NULL THEN 'INVALID_COUNTRY_CODE' END
        ) AS AllReasons
    FROM typed
)

SELECT
    InvoiceNo,
    StockCode,
    Description,
    Quantity,
    InvoiceDate,
    to_date(InvoiceDate)                          AS TransactionDate,
    UnitPrice,
    CAST(Quantity * UnitPrice AS DECIMAL(18,4))   AS LineAmountGBP,
    CustomerID,
    CountryCode,
    CASE
        WHEN Quantity > 0 AND InvoiceNo NOT LIKE 'C%' THEN 'SALE'
        WHEN Quantity < 0                             THEN 'RETURN'
    END                                           AS TransactionType,
    NULLIF(AllReasons, '')                        AS RejectReason,
    RawQuantity,
    RawInvoiceDate,
    RawUnitPrice,
    RawCustomerID,
    RawCountryCode
FROM with_reasons
