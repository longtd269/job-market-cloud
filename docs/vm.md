# VM `jmc-runner`

Máy chạy pipeline JobPulse (ingest → load → dbt) thay cho laptop. Crawler vẫn chạy trên laptop và thả HTML vào lake bằng `jmc.drop`.

## Thông số

| Mục           | Giá trị                                                                                   |
| -------------- | ------------------------------------------------------------------------------------------- |
| Project / zone | `jmc-01` / `us-central1-a` (cùng region với BigQuery và bucket lake)                 |
| Loại máy     | `e2-micro`: 2 vCPU chia sẻ, 1 GB RAM, thêm 2 GB swap (`/swapfile`)                    |
| Đĩa          | `pd-standard` 30 GB, Debian 12 (Python 3.11)                                              |
| Danh tính     | `sa-pipeline@jmc-01.iam.gserviceaccount.com` gắn vào máy, scope `cloud-platform`     |
| Credential     | Lấy từ metadata server. **Không có key file**, không impersonate                 |
| Truy cập      | SSH chỉ qua IAP (`35.235.240.0/20`), rule `default-allow-ssh` đã xoá; OS Login bật |
| Code           | `~/job-market-cloud`, venv tại `~/job-market-cloud/.venv`                              |
| Nhãn          | `app=jobpulse`, `env=dev`                                                               |

## Chi phí dự kiến

0 đ/tháng, vì máy nằm trong free tier: 1 e2-micro ở `us-central1`, đĩa standard ≤ 30 GB, egress ra Internet ≤ 1 GB. Traffic tới GCS và BigQuery cùng region không tính là egress.

Các thao tác sẽ phát sinh tiền: đổi loại máy hoặc region, đổi đĩa sang `pd-balanced`/SSD hoặc lớn hơn 30 GB, tạo snapshot, gắn đĩa thứ hai, tạo VM thứ hai, giữ static IP khi không dùng.

Kiểm tra trên Billing → Reports, lọc theo service Compute Engine: TODO ().

## Vào máy

```bash
gcloud compute ssh jmc-runner --zone=us-central1-a --tunnel-through-iap
```

SSH không có `--tunnel-through-iap` sẽ bị timeout. Đó là hành vi mong muốn, không phải lỗi.

Kiểm tra danh tính trên máy:

```bash
curl -s -H "Metadata-Flavor: Google" \
  http://169.254.169.254/computeMetadata/v1/instance/service-accounts/default/email
```

## Chạy pipeline bằng tay

Trên laptop, trước khi chạy:

```bash
python -m jmc.drop --date YYYY-MM-DD --dir <thư mục html>
```

Trên VM:

```bash
cd ~/job-market-cloud
set -a; source .env; set +a      # GCP_PROJECT, LAKE_BUCKET
source .venv/bin/activate

D=YYYY-MM-DD
python -m jmc.ingest --date $D
python -m jmc.load   --date $D
cd dbt
dbt source freshness --target vm
dbt build --target vm
```

Target `vm` trong `dbt/profiles.yml` giống `dev` nhưng có `threads: 2`, vì máy chỉ có 1 GB RAM.

## Số đo (2026-12-15, data ngày 2026-12-15)

| Bước                    | Thời gian      | RAM tối đa | Exit code |
| ------------------------- | --------------- | ------------ | --------- |
| `jmc.ingest`            | 24.8 s          | ~314 MB      | 0         |
| `jmc.load`              | 5.8 s           | ~151 MB      | 0         |
| `dbt build --target vm` | 37.2 s          | ~261 MB      | 0         |
| **Tổng**           | **~68 s** |              |           |

Đo bằng `/usr/bin/time -v` (gói `time`). Bước tốn RAM nhất là ingest, do parse HTML bằng BeautifulSoup và dựng bảng bằng pandas trong bộ nhớ. RAM của bước này tăng theo số file HTML mỗi ngày. Nếu crawler lấy nhiều trang hơn, đây là bước chạm trần 1 GB đầu tiên.

## Dựng lại từ đầu

Ước tính khoảng 10 phút, phần lớn là thời gian `pip install`.

1. Trên laptop, tạo máy và firewall: `bash infra/vm/create_vm.sh`
2. Vào máy (lệnh IAP ở trên), rồi cài môi trường:
   ```bash
   curl -fsSL https://raw.githubusercontent.com/longtd269/job-market-cloud/master/infra/vm/bootstrap.sh | bash
   ```
3. Tạo `~/job-market-cloud/.env` từ `.env.example`.
4. Kiểm tra: `python scripts/whoami_bq.py` phải in ra `sa-pipeline`, và `dbt debug --target vm` phải báo OK.

`bootstrap.sh` chạy lại nhiều lần vẫn an toàn: swap chỉ tạo một lần, repo có sẵn thì `git pull`.

## Dừng và bật máy

```bash
gcloud compute instances stop  jmc-runner --zone=us-central1-a
gcloud compute instances start jmc-runner --zone=us-central1-a
```

Khi máy tắt thì không tính giờ chạy, nhưng đĩa vẫn được tính (vẫn nằm trong 30 GB miễn phí). Từ Bài 11, máy phải **luôn bật** để cron chạy lúc nửa đêm.

## Quyền tối thiểu (đã kiểm chứng từ VM)

Các lệnh sau đều bị từ chối, đúng như thiết kế:

- `bq ls lab`: sa-pipeline không có quyền trên dataset `lab`.
- Tạo dataset mới: không được.
- `gcloud compute instances list`: SA không có quyền Compute.

Ai vào được máy này thì dùng được đúng các quyền của `sa-pipeline`: đọc ghi lake và 4 dataset pipeline, không hơn.

## Lịch chạy và cảnh báo

Cron chạy mỗi giờ từ 20:05 đến 23:05 giờ VN. Log sẽ ở `/.jmc/logs/` và cờ (state) ở `/.jmc/state/`

🟢 Chạy thành công.

🟡 Chưa có dữ liệu, Local cần crawl và drop lên landing.

🔴 Lỗi cần đọc log, sửa, xoá cờ nếu cần, chạy lại.

Cách chạy lại một ngày cũ (backfill): `scripts/run_pipeline.sh 2026-12-14`.

Webhook nằm ở Secret Manager tên `discord-webhook`. Đổi webhook bằng `gcloud secrets versions add`.
