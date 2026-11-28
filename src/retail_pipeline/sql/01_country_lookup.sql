-- Split "1,United Kingdom" into CountryCode + CountryName.
-- DISTINCT removes exact duplicate rows (the source has "35,USA" twice).
-- Plain CAST on purpose: a broken code in reference data should stop the job.

CREATE OR REPLACE TEMP VIEW country_lookup AS
SELECT DISTINCT
    CAST(TRIM(split(raw_value, ',', 2)[0]) AS INT) AS CountryCode,
    TRIM(split(raw_value, ',', 2)[1])              AS CountryName
FROM raw_country_lookup
WHERE raw_value IS NOT NULL
