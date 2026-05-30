#!/usr/bin/env bash
set -euo pipefail

RESOURCE_GROUP="rg-superstore-pipeline"
STORAGE_ACCOUNT="stsupertore001"
ADF_NAME="adf-superstore-pipeline"

echo "▶ Retrieving ADF Managed Identity Principal ID..."
ADF_PRINCIPAL=$(az datafactory show \
  --name "$ADF_NAME" \
  --resource-group "$RESOURCE_GROUP" \
  --query "identity.principalId" \
  --output tsv)

echo "   Principal ID: $ADF_PRINCIPAL"

echo "▶ Retrieving Storage Account Resource ID..."
STORAGE_ID=$(az storage account show \
  --name "$STORAGE_ACCOUNT" \
  --resource-group "$RESOURCE_GROUP" \
  --query "id" \
  --output tsv)

echo "   Storage ID: $STORAGE_ID"

echo ""
echo "▶ Assigning 'Storage Blob Data Contributor' to ADF Managed Identity..."
az role assignment create \
  --assignee "$ADF_PRINCIPAL" \
  --role "Storage Blob Data Contributor" \
  --scope "$STORAGE_ID" \
  --output table

RESOURCE_GROUP_ID=$(az group show \
  --name "$RESOURCE_GROUP" \
  --query "id" \
  --output tsv)

echo ""
echo "▶ Assigning 'Reader' role to current user on Resource Group (optional reviewer access)..."
CURRENT_USER=$(az ad signed-in-user show --query "id" --output tsv 2>/dev/null || echo "")
if [[ -n "$CURRENT_USER" ]]; then
  az role assignment create \
    --assignee "$CURRENT_USER" \
    --role "Contributor" \
    --scope "$RESOURCE_GROUP_ID" \
    --output table
else
  echo "   Skipped — could not resolve current user principal."
fi

echo ""
echo "✅ IAM role assignments complete."
echo ""
echo "Summary:"
echo "  ADF Managed Identity  → Storage Blob Data Contributor → Storage Account"
echo "  Current User          → Contributor                   → Resource Group"
