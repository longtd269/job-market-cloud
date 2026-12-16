#!/usr/bin/env bash
set -euo pipefail

PROJECT=jmc-01
ZONE=us-central1-a
VM=jmc-runner
SA=sa-pipeline@${PROJECT}.iam.gserviceaccount.com

gcloud compute instances create "$VM" \
  --project="$PROJECT" \
  --zone="$ZONE" \
  --machine-type=e2-micro \
  --image-family=debian-12 \
  --image-project=debian-cloud \
  --boot-disk-size=30GB \
  --boot-disk-type=pd-standard \
  --service-account="$SA" \
  --scopes=cloud-platform \
  --shielded-secure-boot \
  --metadata=enable-oslogin=TRUE \
  --labels=app=jobpulse,env=dev

# Rule cho IAP
gcloud compute firewall-rules describe allow-ssh-from-iap >/dev/null 2>&1 || \
  gcloud compute firewall-rules create allow-ssh-from-iap --network=default \
    --direction=INGRESS --action=allow --rules=tcp:22 --source-ranges=35.235.240.0/20gcloud compute firewall-rules describe allow-ssh-from-iap >/dev/null 2>&1 || \
  gcloud compute firewall-rules create allow-ssh-from-iap --network=default \
    --direction=INGRESS --action=allow --rules=tcp:22 --source-ranges=35.235.240.0/20

# Gỡ rule mở cho cả Internet
gcloud compute firewall-rules delete default-allow-ssh --quiet 2>/dev/null || true