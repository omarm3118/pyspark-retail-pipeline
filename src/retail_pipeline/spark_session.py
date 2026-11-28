import os

from pyspark.sql import SparkSession

from retail_pipeline.config import JAVA_17_HOME


def create_spark():
    os.environ.setdefault("JAVA_HOME", JAVA_17_HOME)
    spark = (
        SparkSession.builder
        .appName("retail_pipeline")
        .master("local[*]")
        .config("spark.sql.session.timeZone", "UTC")
        .config("spark.sql.shuffle.partitions", "8")
        .config("spark.ui.showConsoleProgress", "false")
        .getOrCreate()
    )
    spark.sparkContext.setLogLevel("ERROR")
    return spark
