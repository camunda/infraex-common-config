#!/usr/bin/env bash
# Runs RETRY_COMMAND with bash until it succeeds, up to RETRY_MAX_ATTEMPTS times.
# RETRY_TIMEOUT_MINUTES bounds each attempt, RETRY_WAIT_SECONDS separates two attempts.
set -euo pipefail

for name in RETRY_MAX_ATTEMPTS RETRY_TIMEOUT_MINUTES RETRY_WAIT_SECONDS; do
  if [[ ! "${!name}" =~ ^[0-9]+$ || "${!name}" -lt 1 && "${name}" != RETRY_WAIT_SECONDS ]]; then
    echo "::error::${name} must be a positive integer, got '${!name}'."
    exit 1
  fi
done

script="$(mktemp "${RUNNER_TEMP:-${TMPDIR:-/tmp}}/retry.XXXXXX")"
trap 'rm -f "${script}"' EXIT
printf '%s\n' "${RETRY_COMMAND}" > "${script}"

for ((attempt = 1; attempt <= RETRY_MAX_ATTEMPTS; attempt++)); do
  if timeout "${RETRY_TIMEOUT_MINUTES}m" bash "${script}"; then
    exit 0
  fi
  echo "Attempt ${attempt}/${RETRY_MAX_ATTEMPTS} failed."
  if ((attempt < RETRY_MAX_ATTEMPTS)); then
    sleep "${RETRY_WAIT_SECONDS}"
  fi
done
echo "::error::The command failed after ${RETRY_MAX_ATTEMPTS} attempts."
exit 1
