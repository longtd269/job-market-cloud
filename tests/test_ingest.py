import json
from datetime import date

import pandas as pd

from jmc import ingest

PAGES = {
    "page_1": [
        {"job_title": "Data Engineer", "link_description": "https://x.vn/1?utm=a", "salary": "Thoả thuận"},
    ],
    "page_2": [
        {"job_title": "Data Engineer", "link_description": "https://x.vn/1?utm=b", "salary": "Thoả thuận"},
        {"job_title": "Data Analyst", "link_description": "https://x.vn/2", "salary": float("nan")},
    ],
}


def fake_parse(html, crawl_date):
    return pd.DataFrame(PAGES[html])


def test_build_records_bo_trung_va_gan_metadata(monkeypatch):
    monkeypatch.setattr(ingest, "parse_list_page", fake_parse)

    records = ingest.build_records([("gs://b/p1.html", "page_1"), ("gs://b/p2.html", "page_2")], date(2026, 11, 20))

    assert [r["job_url"] for r in records] == ["https://x.vn/1", "https://x.vn/2"]
    assert records[0]["_source_file"] == "gs://b/p1.html"  # giữ bản gặp đầu tiên
    assert records[1]["salary"] is None                     # NaN -> null trong JSON
    assert records[1]["job_title"] == "Data Analyst"        # giữ tên cột gốc
    assert all(r["_ingested_at"] for r in records)
    assert all(r["ingest_date"] == "2026-11-20" for r in records)


def test_to_jsonl_mot_dong_mot_record_va_giu_tieng_viet():
    text = ingest.to_jsonl([{"city": "Hà Nội", "d": date(2026, 11, 20)}, {"city": "Huế"}])
    lines = text.splitlines()
    assert len(lines) == 2
    assert "Hà Nội" in lines[0]
    assert json.loads(lines[0])["d"] == "2026-11-20"