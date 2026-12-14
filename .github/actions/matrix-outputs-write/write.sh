#!/usr/bin/env bash
# Writes the outputs of one matrix job as {"<matrix key>": {<name>: <value>, ...}} into
# <OUT_DIR>/<MATRIX_STEP_NAME>, and prints the artifact name to use for the upload.
#
# MATRIX_OUTPUTS is a list of `name: value` lines (a value ends at the end of its line).
# The artifact name is unique for each matrix key: the key is reduced to the characters
# that an artifact name accepts, and a hash of the raw key keeps two keys apart.
set -euo pipefail

if [[ ! "${MATRIX_STEP_NAME}" =~ ^[A-Za-z0-9._-]+$ ]]; then
  echo "::error::matrix-step-name must match [A-Za-z0-9._-]+, got '${MATRIX_STEP_NAME}'."
  exit 1
fi
if [[ -z "${MATRIX_KEY}" ]]; then
  echo "::error::matrix-key must not be empty."
  exit 1
fi

mkdir -p "${OUT_DIR}"
jq -cn --arg key "${MATRIX_KEY}" --arg raw "${MATRIX_OUTPUTS}" '
  {($key): ($raw | split("\n")
    | map(select(test("^\\s*$") | not)
        | capture("^\\s*(?<k>[^:\\s][^:]*):[ \\t]?(?<v>.*)$"))
    | map({(.k): .v}) | add // {})}' > "${OUT_DIR}/${MATRIX_STEP_NAME}"

safe_key="$(printf '%s' "${MATRIX_KEY}" | tr -c 'A-Za-z0-9._-' '_' | cut -c1-80)"
hash="$(printf '%s' "${MATRIX_KEY}" | sha256sum | cut -c1-8)"
echo "artifact-name=matrix-outputs-${MATRIX_STEP_NAME}-${safe_key}-${hash}" >> "${GITHUB_OUTPUT:-/dev/stdout}"
echo "file=${OUT_DIR}/${MATRIX_STEP_NAME}" >> "${GITHUB_OUTPUT:-/dev/stdout}"
