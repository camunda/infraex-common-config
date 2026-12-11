#!/bin/bash
# Posts SLACK_PAYLOAD with chat.postMessage and fails when Slack answers ok=false.
set -euo pipefail

response="$(printf '%s' "${SLACK_PAYLOAD}" | curl -fsS -X POST https://slack.com/api/chat.postMessage \
  -H "Authorization: Bearer ${SLACK_BOT_TOKEN}" -H 'Content-Type: application/json; charset=utf-8' --data-binary @-)"
ok="$(jq -r '.ok' <<< "${response}")"
if [ "${ok}" != "true" ]; then
  echo "::error::Slack chat.postMessage failed: $(jq -r '.error // "unknown"' <<< "${response}")"
  exit 1
fi
if [ -n "${GITHUB_OUTPUT:-}" ]; then
  {
    echo "ok=${ok}"
    echo "ts=$(jq -r '.ts' <<< "${response}")"
    echo "channel_id=$(jq -r '.channel' <<< "${response}")"
  } >> "${GITHUB_OUTPUT}"
fi
