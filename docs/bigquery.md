# BigQuery

- Dataset: raw, staging, intermediate, marts, lab (us-central1), tạo bằng infra/bigquery/datasets.sql
- Quyền: sa-pipeline có dataEditor trên 4 dataset pipeline (infra/bigquery/grants.sql)
- Hàng rào: ~/.bigqueryrc maximum_bytes_billed = 1 GB; bảng thật luôn partition theo ngày + require_partition_filter

## Kết quả phòng lab (ngày 2026-11-25)

Bảng jobs_flat: 2,000,000 dòng, 532.66 MB

| Query | Mô tả                       | Ước tính | Bytes billed | Ghi chú                                                                                                                                               |
| ----- | ----------------------------- | ----------- | ------------ | ------------------------------------------------------------------------------------------------------------------------------------------------------ |
| Q1    | Phẳng, 1 ngày               | 40.44 MB    | 41 MB        |                                                                                                                                                        |
| Q2    | Partition, 1 ngày            | 414.06 KB   | 10 MB        |                                                                                                                                                        |
| Q3    | Chạy lại Q2                 | 414.06 KB   | 0 B          | (results cached)                                                                                                                                       |
| Q4    | Quên lọc ngày              |             |              | Báo lỗi<br />Cannot query over table 'jmc-01.lab.jobs_part' without a filter over column(s) 'ingest_date' that can be used for partition elimination |
| Q5    | CAST cột partition           | 414.06 KB   | 10 MB        |                                                                                                                                                        |
| Q6    | SELECT * LIMIT 10             | 5.33 MB     | 10 MB        |                                                                                                                                                        |
| Q7    | Tháng + city, không cluster | 21.18 MB    | 22 MB        |                                                                                                                                                        |
| Q8    | Tháng + city, có cluster    | 21.18 MB    | 21 MB        |                                                                                                                                                        |


## Rút ra

- **Tối ưu hóa chi phí truy vấn:** Sử dụng phân vùng (Partitioning) và phân cụm (Clustering) giúp giảm đáng kể lượng dữ liệu quét (bytes scanned), từ đó tiết kiệm chi phí lưu trữ và xử lý trên BigQuery.
- **Đảm bảo tính toàn vẹn dữ liệu thô:** Lưu trữ dữ liệu nguyên bản ở tầng `raw` với định dạng linh hoạt (như `JSON` hoặc `STRING` cho các trường dễ thay đổi) giúp tránh lỗi pipeline khi nguồn dữ liệu thay đổi cấu trúc đột ngột.
- **Tách biệt rõ ràng các tầng dữ liệu:** Phân chia rạch ròi giữa dữ liệu thô (`raw`) và dữ liệu đã làm sạch (`staging`/`mart`) giúp dễ dàng truy vết lỗi (debugging) và tái xử lý (backfill) khi cần.

## Thiết kế bảng

- **Lựa chọn thiết kế:**
  - **Partitioning (Phân vùng):** Phân vùng theo ngày (`DAY`) dựa trên cột thời gian thu thập dữ liệu (`ingested_at`).
  - **Clustering (Phân cụm):** Phân cụm theo các cột thường xuyên dùng để lọc hoặc gom nhóm như company,  job_title và address.
  - **Chế độ ghi dữ liệu:** partition decorator và WRITE_TRUNCATE
- **Lý do lựa chọn:**
  - **Giảm lượng dữ liệu quét:** Các truy vấn phân tích hoặc ETL thường chỉ lấy dữ liệu trong một khoảng ngày gần nhất; `Partitioning` theo `ingested_at` giúp BigQuery bỏ qua các phân vùng cũ không liên quan.
  - **Tăng tốc độ lọc và định giá truy vấn chính xác:** `Clustering` theo company,  job_title và address, sắp xếp dữ liệu vật lý liền kề nhau, giúp các mệnh đề `WHERE` hoặc `GROUP BY` chạy nhanh hơn mà không tốn thêm chi phí quản lý như tạo thêm bảng phụ.
  - **An toàn cho việc khôi phục dữ liệu:** Ghi theo partition (WRITE_TRUNCATE) ở tầng `raw` đảm bảo không làm mất dữ liệu lịch sử nếu quá trình biến đổi ở tầng sau gặp sự cố.

## Bảng `raw.jobs`

- **Mục đích:** Lưu trữ dữ liệu tin tuyển dụng thô được thu thập từ các nguồn bên ngoài trước khi đưa vào bước làm sạch và chuẩn hóa.
- **Cấu trúc bảng (Schema đề xuất):**



| field name       | mode     | type      | description                                         |
| ---------------- | -------- | --------- | --------------------------------------------------- |
| ingest_date      | REQUIRED | DATE      | Ngày dữ liệu, trùng với ingest_date trên lake |
| created_date     |          | STRING    |                                                     |
| job_title        |          | STRING    |                                                     |
| company          |          | STRING    |                                                     |
| salary           |          | STRING    | Chuỗi lương thô                                 |
| address          |          | STRING    |                                                     |
| time             |          | STRING    | Nhãn cập nhật thô                               |
| link_description |          | STRING    |                                                     |
| job_url          | REQUIRED | STRING    | link_description bỏ query string                   |
| _source_file     |          | STRING    |                                                     |
| _ingested_at     |          | TIMESTAMP |                                                     |
