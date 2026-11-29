from datetime import date

from jmc.load import partition_target, source_uri


def test_partition_target_uses_decorator():
    assert partition_target("jmc-01", date(2026, 11, 5)) == "jmc-01.raw.jobs$20261105"


def test_source_uri_only_matches_jsonl():
    uri = source_uri("jmc-01-lake", "topcv", date(2026, 11, 5))
    assert uri == "gs://jmc-01-lake/raw/source=topcv/ingest_date=2026-11-05/*.jsonl"