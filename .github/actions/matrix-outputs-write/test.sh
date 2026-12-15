#!/usr/bin/env bash
# Tests write.sh: file format, empty values, unsafe matrix keys, input validation.
set -euo pipefail

here="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
work="$(mktemp -d)"
trap 'rm -rf "${work}"' EXIT

write() { # step key outputs
  MATRIX_STEP_NAME="$1" MATRIX_KEY="$2" MATRIX_OUTPUTS="$3" OUT_DIR="${work}/out" GITHUB_OUTPUT="${work}/gh-output" "${here}/write.sh"
}
check() { [[ "$1" == "$2" ]] || { echo "FAIL $3: got '$1', want '$2'"; exit 1; }; }

: > "${work}/gh-output"
write build-image 'distro-a-scenario b' 'kubeconfig: abc==
empty:
spaced: a: b
'
check "$(cat "${work}/out/build-image")" '{"distro-a-scenario b":{"kubeconfig":"abc==","empty":"","spaced":"a: b"}}' "file content"
echo "ok file format"

name="$(sed -n 's/^artifact-name=//p' "${work}/gh-output")"
[[ "${name}" =~ ^matrix-outputs-build-image-distro-a-scenario_b-[0-9a-f]{8}$ ]] || { echo "FAIL artifact name '${name}'"; exit 1; }
echo "ok artifact name is valid and sanitized"

: > "${work}/gh-output"; write s 'a/b' 'x: 1'
first="$(sed -n 's/^artifact-name=//p' "${work}/gh-output")"
: > "${work}/gh-output"; write s 'a:b' 'x: 1'
second="$(sed -n 's/^artifact-name=//p' "${work}/gh-output")"
[[ "${first}" != "${second}" ]] || { echo "FAIL: keys that sanitize alike share a name"; exit 1; }
echo "ok colliding keys stay distinct"

if write 'bad/name' k 'x: 1' > /dev/null 2>&1; then echo "FAIL: accepted a bad step name"; exit 1; fi
if write s '' 'x: 1' > /dev/null 2>&1; then echo "FAIL: accepted an empty key"; exit 1; fi
echo "ok input validation"
