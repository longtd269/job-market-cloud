
{% docs job_url %}
Link tin tuyển dụng trên TopCV đã bỏ query string (phần sau dấu `?`).
Đây là định danh của một tin: cùng một job_url xuất hiện ở nhiều ngày là cùng một tin.
{% enddocs %}

{% docs ingest_date %}
Ngày dữ liệu, trùng với `ingest_date=` trên đường dẫn lake.
Là ngày crawler thu thập trang, không phải ngày công ty đăng tin.
{% enddocs %}

{% docs salary_mid_trieu %}
Lương đại diện, đơn vị triệu đồng/tháng.
Có cả min và max thì lấy trung bình; chỉ có một đầu ("Trên 20 triệu", "Tới 15 triệu") thì lấy đầu đó.
USD quy đổi theo biến `usd_to_vnd_trieu` trong `dbt_project.yml`.
{% enddocs %}

{% docs sample_caveat %}
**Lưu ý về mẫu:** mỗi lần thu thập lấy khoảng 1.500 tin mới nhất trên TopCV
(một số trang cố định), không phải toàn bộ thị trường. Số tin theo ngày phản ánh
độ sâu của crawler nhiều hơn là quy mô thị trường.
{% enddocs %}
