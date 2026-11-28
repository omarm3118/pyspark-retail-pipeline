import csv
from datetime import datetime

from openpyxl import load_workbook

from retail_pipeline.config import COUNTRY_LOOKUP_CSV, INPUT_DIR, RETAIL_CSV


def to_text(value):
    if value is None:
        return ""
    if isinstance(value, datetime):
        return value.strftime("%Y-%m-%d %H:%M:%S")
    return str(value)


def excel_to_csv(xlsx_path, csv_path):
    csv_path.parent.mkdir(parents=True, exist_ok=True)
    workbook = load_workbook(xlsx_path, read_only=True)
    sheet = workbook.worksheets[0]
    rows_written = 0
    with open(csv_path, "w", newline="", encoding="utf-8") as f:
        writer = csv.writer(f)
        for row in sheet.iter_rows(values_only=True):
            writer.writerow([to_text(v) for v in row])
            rows_written += 1
    workbook.close()
    return rows_written - 1


def convert_all():
    files = {
        "Retail.xlsx": RETAIL_CSV,
        "country_lookup.xlsx": COUNTRY_LOOKUP_CSV,
    }
    for excel_name, csv_path in files.items():
        data_rows = excel_to_csv(INPUT_DIR / excel_name, csv_path)
        print(f"{excel_name} -> data/staging/{csv_path.name}: {data_rows:,} data rows")


if __name__ == "__main__":
    convert_all()
