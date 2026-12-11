#!/bin/bash
# Logs in to Azure with the OIDC token of the job. Needs `id-token: write`.
set -euo pipefail

federated_token="$(curl -fsS -H "Authorization: Bearer ${ACTIONS_ID_TOKEN_REQUEST_TOKEN}" \
  "${ACTIONS_ID_TOKEN_REQUEST_URL}&audience=api://AzureADTokenExchange" | jq -er .value)"
echo "::add-mask::${federated_token}"
az login --service-principal --username "${AZURE_CLIENT_ID}" --tenant "${AZURE_TENANT_ID}" \
  --federated-token "${federated_token}" --allow-no-subscriptions --output none
az account set --subscription "${AZURE_SUBSCRIPTION_ID}"
