"""Job load: JSONL trong raw/ trên GCS -> một partition của BigQuery raw.jobs.

Cách chạy:  python -m jmc.load --date 2026-11-20
Mã thoát:   0 thành công · 1 lỗi · 2 raw chưa sẵn sàng"""

import argparse
import logging
import sys
from datetime import date

from google.cloud import bigquery, storage

from jmc import config
from jmc.lake import SUCCESS, raw_prefix

logger = logging.getLogger(__name__)

TABLE = "raw.jobs"


class RawNotReady(Exception):
    """Partition raw của ngày cần load chưa có _SUCCESS.""" 

def partition_target(project: str, ingest_date: date) -> str:
    """Bảng đích kèm partition decorator, ví dụ jmc-01.raw.jobs$20261120."""
    return f"{project}.{TABLE}${ingest_date:%Y%m%d}"

def source_uri(bucket: str, source: str, ingest_date: date) -> str:
    """Wildcard chỉ khớp file dữ liệu, không khớp _SUCCESS."""    
    return f"gs://{bucket}/{raw_prefix(source, ingest_date)}*.jsonl"

def ensure_raw_ready(client: storage.Client, bucket: str, source: str, ingest_date: date) -> None:
    marker = raw_prefix(source, ingest_date) + SUCCESS
    if not client.bucket(bucket).blob(marker).exists():
        raise RawNotReady(f"Chưa có gs://{bucket}/{marker}")

def run(ingest_date: date):
    gcs = storage.Client(project=config.GCP_PROJECT)
    ensure_raw_ready(gcs, config.LAKE_BUCKET, config.SOURCE, ingest_date)

    bq = bigquery.Client(project=config.GCP_PROJECT, location= config.BQ_LOCATION)
    table = bq.get_table(f"{config.GCP_PROJECT}.{TABLE}")    
    job_config = bigquery.LoadJobConfig(
        source_format=bigquery.SourceFormat.NEWLINE_DELIMITED_JSON,
        schema=table.schema,
        write_disposition=bigquery.WriteDisposition.WRITE_TRUNCATE,
        ignore_unknown_values=False,
        max_bad_records=0,
    )

    # jsonl file
    uri = source_uri(config.LAKE_BUCKET, config.SOURCE, ingest_date)
    # database table
    target = partition_target(config.GCP_PROJECT, ingest_date)
    job = bq.load_table_from_uri(uri, target, job_config=job_config)
    job.result()
    logger.info("Đã load %d dòng từ %s vào %s (job %s)", job.output_rows, uri, target, job.job_id)
    return job.output_rows

def main(argv: list[str] | None = None) -> int:
    logging.basicConfig(level=logging.INFO, format="%(asctime)s %(levelname)s %(name)s: %(message)s")
    parser = argparse.ArgumentParser(description="raw JSONL -> BigQuery raw.jobs")
    parser.add_argument("--date", type=date.fromisoformat, required=True, help="Ngày dữ liệu, YYYY-MM-DD")
    args = parser.parse_args(argv)
    try:
        run(args.date)
    except RawNotReady as exc:
        logger.error("%s", exc)
        return config.EXIT_NOT_READY
    except Exception:
        logger.exception("Load thất bại")
        return 1
    return 0


if __name__ == "__main__":
    sys.exit(main())