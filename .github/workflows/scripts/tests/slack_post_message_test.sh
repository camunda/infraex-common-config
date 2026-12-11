#!/bin/bash
# Exercises slack_post_message.sh against a stubbed curl.
set -uo pipefail

HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
SCRIPT="$HERE/../slack_post_message.sh"
FAIL=0

check() { # check <name> <curl stub answer> <expected exit code> <expected GITHUB_OUTPUT content>
  local dir out rc
  dir="$(mktemp -d)"
  printf '#!/bin/bash\ncat >/dev/null\nprintf %%s %q\n' "$2" >"$dir/curl"
  chmod +x "$dir/curl"
  out="$dir/output"
  : >"$out"
  PATH="$dir:$PATH" SLACK_PAYLOAD='{}' SLACK_BOT_TOKEN=t GITHUB_OUTPUT="$out" bash "$SCRIPT" >/dev/null 2>&1
  rc=$?
  if [ "$rc" -eq "$3" ] && [ "$(cat "$out")" = "$4" ]; then echo "ok   $1"; else echo "FAIL $1 (rc=$rc)"; FAIL=1; fi
}

check "ok response sets ts" '{"ok":true,"ts":"1.2","channel":"C1"}' 0 $'ok=true\nts=1.2\nchannel_id=C1'
check "ok=false fails" '{"ok":false,"error":"channel_not_found"}' 1 ''
exit "$FAIL"
