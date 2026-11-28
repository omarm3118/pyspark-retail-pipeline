from pathlib import Path

PROJECT_ROOT = Path(__file__).resolve().parents[2]

INPUT_DIR = PROJECT_ROOT / "data" / "input"
STAGING_DIR = PROJECT_ROOT / "data" / "staging"
OUTPUT_DIR = PROJECT_ROOT / "output"
SQL_DIR = Path(__file__).resolve().parent / "sql"

RETAIL_CSV = STAGING_DIR / "retail.csv"
COUNTRY_LOOKUP_CSV = STAGING_DIR / "country_lookup.csv"

JAVA_17_HOME = "/opt/homebrew/opt/openjdk@17/libexec/openjdk.jdk/Contents/Home"
