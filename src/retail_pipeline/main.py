from retail_pipeline.config import COUNTRY_LOOKUP_CSV, OUTPUT_DIR, RETAIL_CSV, SQL_DIR
from retail_pipeline.excel_to_csv import convert_all
from retail_pipeline.schemas import RAW_COUNTRY_LOOKUP_SCHEMA, RAW_TRANSACTIONS_SCHEMA
from retail_pipeline.spark_session import create_spark

OUTPUT_TABLES = [
    "clean_transactions",
    "rejected_transactions",
    "top_countries",
    "daily_country_summary",
]
SMALL_OUTPUTS = {"top_countries", "daily_country_summary"}
SAMPLES_DIR = OUTPUT_DIR / "samples"
SAMPLE_ROWS = 20


def load_raw_tables(spark):
    (
        spark.read.csv(
            str(RETAIL_CSV),
            schema=RAW_TRANSACTIONS_SCHEMA,
            header=True,
            escape='"',
        )
        .createOrReplaceTempView("raw_transactions")
    )
    (
        spark.read.csv(
            str(COUNTRY_LOOKUP_CSV),
            schema=RAW_COUNTRY_LOOKUP_SCHEMA,
            header=True,
            escape='"',
        )
        .createOrReplaceTempView("raw_country_lookup")
    )


def run_sql_file(spark, file_name):
    sql_text = (SQL_DIR / file_name).read_text().strip().rstrip(";")
    return spark.sql(sql_text)


def check_country_codes_are_unique(spark):
    duplicates = spark.sql("""
        SELECT CountryCode, COLLECT_LIST(CountryName) AS names
        FROM country_lookup
        GROUP BY CountryCode
        HAVING COUNT(*) > 1
    """).collect()
    if duplicates:
        raise ValueError(f"Country lookup has codes with more than one name: {duplicates}")


def write_outputs(spark):
    for table_name in OUTPUT_TABLES:
        df = spark.table(table_name)
        if table_name in SMALL_OUTPUTS:
            df = df.coalesce(1)
        df.write.mode("overwrite").parquet(str(OUTPUT_DIR / table_name))
        print(f"Wrote output/{table_name}/")


def write_samples_and_schemas(spark):
    SAMPLES_DIR.mkdir(parents=True, exist_ok=True)
    schema_lines = ["# Output schemas", ""]
    for table_name in OUTPUT_TABLES:
        sample = spark.sql(f"SELECT * FROM {table_name} LIMIT {SAMPLE_ROWS}").toPandas()
        sample.to_csv(SAMPLES_DIR / f"{table_name}.csv", index=False)

        schema_lines += [f"## {table_name}", "", "| Column | Type |", "|---|---|"]
        for column in spark.sql(f"DESCRIBE {table_name}").collect():
            schema_lines.append(f"| {column.col_name} | {column.data_type} |")
        schema_lines.append("")
    (SAMPLES_DIR / "OUTPUT_SCHEMAS.md").write_text("\n".join(schema_lines))
    print("Wrote output/samples/ (CSV samples + OUTPUT_SCHEMAS.md)")


def main():
    convert_all()
    spark = create_spark()
    load_raw_tables(spark)

    run_sql_file(spark, "01_country_lookup.sql")
    check_country_codes_are_unique(spark)

    run_sql_file(spark, "02_parsed_transactions.sql")
    spark.sql("CACHE TABLE parsed_transactions")

    run_sql_file(spark, "03_clean_transactions.sql")
    run_sql_file(spark, "04_rejected_transactions.sql")
    run_sql_file(spark, "05_top_countries.sql")
    run_sql_file(spark, "06_daily_country_summary.sql")

    write_outputs(spark)
    write_samples_and_schemas(spark)

    spark.sql("""
        SELECT 'raw_transactions' AS table_name, COUNT(*) AS row_count FROM raw_transactions
        UNION ALL
        SELECT 'country_lookup', COUNT(*) FROM country_lookup
        UNION ALL
        SELECT 'clean_transactions', COUNT(*) FROM clean_transactions
        UNION ALL
        SELECT 'rejected_transactions', COUNT(*) FROM rejected_transactions
        UNION ALL
        SELECT 'top_countries', COUNT(*) FROM top_countries
        UNION ALL
        SELECT 'daily_country_summary', COUNT(*) FROM daily_country_summary
    """).show(truncate=False)
    spark.stop()


if __name__ == "__main__":
    main()
