#!/usr/bin/env bash
set -euo pipefail

STORAGE_ACCOUNT="stsupertore001"
CONTAINER="superstore-raw"
LOCAL_FILE="data/Sample-Superstore.csv"
BLOB_NAME="Sample-Superstore.csv"

if [[ ! -f "$LOCAL_FILE" ]]; then
  echo "❌ Dataset not found at $LOCAL_FILE"
  echo "   Download from: https://www.kaggle.com/datasets/vivek468/superstore-dataset-final"
  exit 1
fi

echo "▶ Uploading $LOCAL_FILE → $CONTAINER/$BLOB_NAME"
az storage blob upload \
  --account-name "$STORAGE_ACCOUNT" \
  --container-name "$CONTAINER" \
  --name "$BLOB_NAME" \
  --file "$LOCAL_FILE" \
  --auth-mode login \
  --overwrite true \
  --output table

echo ""
echo "▶ Verifying upload..."
az storage blob show \
  --account-name "$STORAGE_ACCOUNT" \
  --container-name "$CONTAINER" \
  --name "$BLOB_NAME" \
  --auth-mode login \
  --query "{name:name, size:properties.contentLength, lastModified:properties.lastModified}" \
  --output table

echo ""
echo "✅ Dataset uploaded successfully."
