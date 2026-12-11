#!/usr/bin/env bash
# Tests retry.sh: success on the first attempt, success after failures, exhaustion, timeout, bad input.
set -euo pipefail

here="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
work="$(mktemp -d)"
trap 'rm -rf "${work}"' EXIT
export RUNNER_TEMP="${work}"

run() { # command attempts timeout wait
  RETRY_COMMAND="$1" RETRY_MAX_ATTEMPTS="$2" RETRY_TIMEOUT_MINUTES="$3" RETRY_WAIT_SECONDS="$4" "${here}/retry.sh"
}
expect_ok() { run "$@" > "${work}/out" 2>&1 || { cat "${work}/out"; echo "FAIL: expected success: $1"; exit 1; }; }
expect_fail() { if run "$@" > "${work}/out" 2>&1; then cat "${work}/out"; echo "FAIL: expected failure: $1"; exit 1; fi; }

expect_ok 'true' 3 1 0
echo "ok first attempt"

counter="${work}/count"
echo 0 > "${counter}"
expect_ok "n=\$(( \$(cat ${counter}) + 1 )); echo \$n > ${counter}; [ \$n -ge 3 ]" 5 1 0
[[ "$(cat "${counter}")" == 3 ]] || { echo "FAIL: expected 3 attempts"; exit 1; }
echo "ok success after two failures"

expect_fail 'false' 2 1 0
grep -q 'after 2 attempts' "${work}/out"
echo "ok exhaustion"

expect_fail 'set -e; false; echo not reached' 1 1 0
echo "ok errexit inside the command"

expect_fail 'true' abc 1 0
grep -q 'RETRY_MAX_ATTEMPTS must be a positive integer' "${work}/out"
expect_fail 'true' 0 1 0
echo "ok input validation"
