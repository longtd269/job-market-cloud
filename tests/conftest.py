import os

# Test không gọi GCP thật, chỉ cần config import được
os.environ.setdefault("GCP_PROJECT", "test-project")
os.environ.setdefault("LAKE_BUCKET", "test-bucket")