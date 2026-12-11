#!/usr/bin/env bash
set -euo pipefail

if [[ -z "${ACTIONS_ID_TOKEN_REQUEST_URL:-}" ]]; then
  echo "::error::ACTIONS_ID_TOKEN_REQUEST_URL is not set. Grant 'id-token: write' to the job."
  exit 1
fi
VAULT_URL="${VAULT_URL%/}"
# Loopback http is allowed only so that test.sh can use a mock server.
if [[ "${VAULT_URL}" != https://* && "${VAULT_URL}" != http://127.0.0.1:* ]]; then
  echo "::error::The Vault url must start with https://"
  exit 1
fi

oidc_jwt=$(curl --fail --silent --show-error --retry 3 \
  -H "Authorization: bearer ${ACTIONS_ID_TOKEN_REQUEST_TOKEN}" \
  --get --data-urlencode "audience=${VAULT_AUDIENCE}" \
  "${ACTIONS_ID_TOKEN_REQUEST_URL}" | jq -er '.value')
echo "::add-mask::${oidc_jwt}"

vault_token=$(jq -n --arg jwt "${oidc_jwt}" --arg role "${VAULT_ROLE}" '{jwt: $jwt, role: $role}' \
  | curl --fail --silent --show-error --retry 3 --request POST --data @- \
    "${VAULT_URL}/v1/auth/${VAULT_AUTH_PATH#/}/login" | jq -er '.auth.client_token')
echo "::add-mask::${vault_token}"

revoke() {
  curl --silent --show-error --request POST -H "X-Vault-Token: ${vault_token}" \
    "${VAULT_URL}/v1/auth/token/revoke-self" > /dev/null \
    || echo "::warning::Could not revoke the Vault token."
}
trap revoke EXIT

count=0
json='{}'
while IFS= read -r entry; do
  entry="${entry#"${entry%%[![:space:]]*}"}"
  [[ -z "${entry}" ]] && continue
  spec="${entry%%|*}"
  name=""
  [[ "${entry}" == *"|"* ]] && name="${entry#*|}"
  read -r kv_path key extra <<< "${spec}"
  name=$(echo "${name}" | xargs)
  if [[ -z "${kv_path}" || -z "${key}" || -n "${extra}" ]]; then
    echo "::error::Invalid secrets entry: '${entry}'. Expected '<kv path> <key> [| <ENV_NAME>]'."
    exit 1
  fi
  if [[ -z "${name}" ]]; then
    # Same rule as hashicorp/vault-action: dots become "__", dashes and other symbols are dropped.
    name="${key//./__}"
    name="${name//-/}"
    name="${name//[^[:alnum:]_]/}"
    name=$(printf '%s' "${name}" | tr '[:lower:]' '[:upper:]')
  fi
  if [[ ! "${name}" =~ ^[A-Za-z_][A-Za-z0-9_]*$ ]]; then
    echo "::error::Invalid environment variable name '${name}'."
    exit 1
  fi

  body=$(curl --fail --silent --show-error --retry 3 -H "X-Vault-Token: ${vault_token}" \
    "${VAULT_URL}/v1/${kv_path#/}")
  # KV v2 nests the secret in data.data, KV v1 in data.
  if ! value=$(jq -er --arg key "${key}" '(.data.data // .data)[$key] | select(. != null)' <<< "${body}"); then
    echo "::error::Key '${key}' not found at Vault path '${kv_path}'."
    exit 1
  fi

  while IFS= read -r line; do
    [[ -n "${line}" ]] && echo "::add-mask::${line}"
  done <<< "${value}"

  json=$(jq -c --arg k "${name}" --rawfile v <(printf '%s' "${value}") '. + {($k): $v}' <<< "${json}")
  if [[ "${EXPORT_ENV}" == "true" ]]; then
    delimiter="EOF_$(openssl rand -hex 16)"
    {
      echo "${name}<<${delimiter}"
      printf '%s\n' "${value}"
      echo "${delimiter}"
    } >> "${GITHUB_ENV}"
  fi
  count=$((count + 1))
done < <(printf '%s\n' "${VAULT_SECRETS}" | tr ';' '\n')

if [[ "${count}" -eq 0 ]]; then
  echo "::error::The 'secrets' input has no entry."
  exit 1
fi

delimiter="EOF_$(openssl rand -hex 16)"
{
  echo "secrets<<${delimiter}"
  echo "${json}"
  echo "${delimiter}"
} >> "${GITHUB_OUTPUT}"
