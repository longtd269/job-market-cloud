CREATE TABLE IF NOT EXISTS `jmc-01.raw.jobs` (
  ingest_date      DATE NOT NULL OPTIONS (description = 'Ngày dữ liệu, trùng với ingest_date trên lake'),
  created_date     STRING,
  job_title        STRING,
  company          STRING,
  salary           STRING OPTIONS (description = 'Chuỗi lương thô'),
  address          STRING,
  `time`           STRING OPTIONS (description = 'Nhãn cập nhật thô'),
  link_description STRING,
  job_url          STRING NOT NULL OPTIONS (description = 'link_description bỏ query string'),
  _source_file     STRING,
  _ingested_at     TIMESTAMP
)
PARTITION BY ingest_date
OPTIONS (
  require_partition_filter = TRUE,
  description = 'Bản sao 1-1 của raw/ trên lake. Chỉ jmc.load ghi, theo từng partition.'
);
