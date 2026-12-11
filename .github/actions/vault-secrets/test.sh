#!/usr/bin/env bash
# Runs the `run:` script of action.yml against a mock Vault on loopback.
set -euo pipefail

here="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
work="$(mktemp -d)"
trap 'kill "${server_pid:-}" 2>/dev/null || true; rm -rf "${work}"' EXIT


# The script under test is the inline `run:` of action.yml, so it is the one that runs in CI.
yq '.runs.steps[0].run' "${here}/action.yml" > "${work}/import-secrets.sh"

port=18200
python3 "${here}/tests/mock_vault.py" "${port}" "${work}/revoked" &
server_pid=$!
for _ in $(seq 50); do curl -s "http://127.0.0.1:${port}/oidc" > /dev/null && break; sleep 0.1; done

run() { # run <export_env> <secrets>; prints the exit code
  : > "${work}/env"; : > "${work}/out"
  set +e
  GITHUB_ENV="${work}/env" GITHUB_OUTPUT="${work}/out" EXPORT_ENV="$1" VAULT_SECRETS="$2" \
    ACTIONS_ID_TOKEN_REQUEST_URL="http://127.0.0.1:${port}/oidc?x=1" ACTIONS_ID_TOKEN_REQUEST_TOKEN=t \
    VAULT_URL="http://127.0.0.1:${port}/" VAULT_ROLE=role VAULT_AUTH_PATH=jwt VAULT_AUDIENCE=aud \
    bash -x "${work}/import-secrets.sh" > "${work}/log" 2>&1
  rc=$?
  set -e
}
fail() { echo "FAIL: $1"; cat "${work}/log"; exit 1; }

run true $'secret/data/a K | MYK;\nsecret/data/a multi-line.key\nsecret/data/a password\nkv1/a K | OLD'
[[ ${rc} -eq 0 ]] || fail "valid run exited ${rc}"
json="$(sed -n '/^secrets<</,/^EOF_/p' "${work}/out" | sed '1d;$d')"
[[ "$(jq -c . <<< "${json}")" == '{"MYK":"v2","MULTILINE__KEY":"l1\nl2","PASSWORD":"pw","OLD":"v1"}' ]] \
  || fail "unexpected JSON output: ${json}"
grep -q '^MYK<<' "${work}/env" || fail "MYK is not exported"
grep -q '^::add-mask::l2$' "${work}/log" || fail "second line of a multi-line secret is not masked"
[[ "$(wc -l < "${work}/revoked")" -eq 1 ]] || fail "the Vault token was not revoked"

# Masking: every secret value, in the form it takes in a log and in the JSON output, must be masked
# before the secret is written to the environment or to the step output. The log is an xtrace, so the
# order of the lines is the order of the commands.
run true $'secret/data/a tricky\nsecret/data/a K'
[[ ${rc} -eq 0 ]] || fail "tricky run exited ${rc}"
line_of() { { grep -nxF -m1 -- "$1" "${work}/log" || true; } | cut -d: -f1; }
first_trace() { { grep -nE -m1 -- "$1" "${work}/log" || true; } | cut -d: -f1; }
env_write="$(first_trace '^\+ echo .*TRICKY<<')"
out_write="$(first_trace '^\+ echo .*secrets<<')"
[[ -n "${env_write}" && -n "${out_write}" ]] || fail "could not find the env and output writes in the trace"
# % and CR are escaped for the workflow command; the JSON form keeps quotes, backslashes and \n escaped.
for mask in '::add-mask::q"u\o%2525te%0D' '::add-mask::line2' \
  '::add-mask::q\"u\\o%2525te\r\nline2' '::add-mask::v2' '::add-mask::vault-token' '::add-mask::oidc-jwt'; do
  at="$(line_of "${mask}")"
  [[ -n "${at}" ]] || fail "missing mask line: ${mask}"
  [[ "${at}" -lt "${out_write}" ]] || fail "mask line after the output write: ${mask}"
done
[[ "$(line_of '::add-mask::q"u\o%2525te%0D')" -lt "${env_write}" ]] || fail "tricky value masked after its env write"
json="$(sed -n '/^secrets<</,/^EOF_/p' "${work}/out" | sed '1d;$d')"
[[ "$(jq -r .TRICKY <<< "${json}")" == $'q"u\\o%25te\r\nline2' ]] || fail "JSON output lost the tricky value"

run false 'secret/data/a K'
[[ ${rc} -eq 0 ]] || fail "export_env=false exited ${rc}"
[[ ! -s "${work}/env" ]] || fail "export_env=false still wrote the environment"

run true 'secret/data/a MISSING'
[[ ${rc} -ne 0 ]] || fail "a missing key must fail"
run true 'bad'
[[ ${rc} -ne 0 ]] || fail "a malformed entry must fail"
run true ' ; '
[[ ${rc} -ne 0 ]] || fail "an empty secrets input must fail"

echo "vault-secrets: all tests passed"
