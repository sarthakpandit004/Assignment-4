#!/usr/bin/env bash
set -euo pipefail

RESOURCE_GROUP="rg-superstore-pipeline"
LOCATION="eastus"
STORAGE_ACCOUNT="stsupertore001"
ADF_NAME="adf-superstore-pipeline"
RAW_CONTAINER="superstore-raw"
PROCESSED_CONTAINER="superstore-processed"

echo "▶ Logging in to Azure..."
az account show > /dev/null 2>&1 || az login

echo "▶ Creating Resource Group: $RESOURCE_GROUP"
az group create \
  --name "$RESOURCE_GROUP" \
  --location "$LOCATION" \
  --tags project=superstore-pipeline owner=celebal-intern \
  --output table

echo "▶ Creating Storage Account: $STORAGE_ACCOUNT"
az storage account create \
  --name "$STORAGE_ACCOUNT" \
  --resource-group "$RESOURCE_GROUP" \
  --location "$LOCATION" \
  --sku Standard_LRS \
  --kind StorageV2 \
  --access-tier Hot \
  --allow-blob-public-access false \
  --output table

echo "▶ Creating Blob Containers"
az storage container create \
  --name "$RAW_CONTAINER" \
  --account-name "$STORAGE_ACCOUNT" \
  --auth-mode login \
  --output table

az storage container create \
  --name "$PROCESSED_CONTAINER" \
  --account-name "$STORAGE_ACCOUNT" \
  --auth-mode login \
  --output table

echo "▶ Creating Azure Data Factory: $ADF_NAME"
az datafactory create \
  --resource-group "$RESOURCE_GROUP" \
  --factory-name "$ADF_NAME" \
  --location "$LOCATION" \
  --output table

echo "▶ Enabling System-Assigned Managed Identity on ADF"
az datafactory update \
  --resource-group "$RESOURCE_GROUP" \
  --factory-name "$ADF_NAME" \
  --identity '{"type":"SystemAssigned"}' \
  --output table

echo ""
echo "✅ All resources created successfully."
echo ""
echo "Resource Group : $RESOURCE_GROUP"
echo "Storage Account: $STORAGE_ACCOUNT"
echo "Raw Container  : $RAW_CONTAINER"
echo "Processed Cntr : $PROCESSED_CONTAINER"
echo "Data Factory   : $ADF_NAME"
