-- Rejected rows with the values as they were in the file, plus the reason.

CREATE OR REPLACE TEMP VIEW rejected_transactions AS
SELECT
    InvoiceNo,
    StockCode,
    Description,
    RawQuantity    AS Quantity,
    RawInvoiceDate AS InvoiceDate,
    RawUnitPrice   AS UnitPrice,
    RawCustomerID  AS CustomerID,
    RawCountryCode AS CountryCode,
    RejectReason
FROM parsed_transactions
WHERE RejectReason IS NOT NULL
