#!/usr/bin/env bash
set -euo pipefail

REPO=https://github.com/longtd269/job-market-cloud.git
APP_DIR=$HOME/job-market-cloud

# 1. Swap 2 GB: e2-micro chỉ có 1 GB RAM
if ! swapon --show | grep -q /swapfile; then
  sudo fallocate -l 2G /swapfile
  sudo chmod 600 /swapfile
  sudo mkswap /swapfile
  sudo swapon /swapfile
  echo '/swapfile none swap sw 0 0' | sudo tee -a /etc/fstab
fi

# 2. Gói hệ thống
sudo apt-get update -y
sudo apt-get install -y git python3-venv python3-pip time

#Set time zone Vietnam
sudo timedatectl set-timezone Asia/Ho_Chi_Minh
sudo systemctl restart cron
(crontab -l 2>/dev/null | grep -v run_pipeline; echo "5 20-23 * * * $APP_DIR/scripts/run_pipeline.sh") | crontab -

# 3. Code
if [ -d "$APP_DIR/.git" ]; then
  git -C "$APP_DIR" pull --ff-only
else
  git clone "$REPO" "$APP_DIR"
fi

# 4. Môi trường Python
cd "$APP_DIR"
python3 -m venv .venv
.venv/bin/pip install --upgrade pip
.venv/bin/pip install --no-cache-dir -r requirements.txt
.venv/bin/pip install --no-cache-dir -e .

echo "bootstrap OK: $(.venv/bin/python --version), $(.venv/bin/dbt --version | head -1)"