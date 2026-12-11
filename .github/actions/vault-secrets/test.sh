#!/usr/bin/env bash
# Runs import-secrets.sh against a mock Vault on loopback.
set -euo pipefail

here="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
work="$(mktemp -d)"
trap 'kill "${server_pid:-}" 2>/dev/null || true; rm -rf "${work}"' EXIT

cat > "${work}/mock.py" <<'PY'
import http.server, json, sys

class Handler(http.server.BaseHTTPRequestHandler):
    def log_message(self, *args):
        pass

    def reply(self, body, code=200):
        data = json.dumps(body).encode()
        self.send_response(code)
        self.send_header("Content-Length", str(len(data)))
        self.end_headers()
        self.wfile.write(data)

    def do_GET(self):
        if self.path.startswith("/oidc"):
            return self.reply({"value": "oidc-jwt"})
        if self.headers.get("X-Vault-Token") != "vault-token":
            return self.reply({}, 403)
        if self.path == "/v1/secret/data/a":
            return self.reply({"data": {"data": {"K": "v2", "multi-line.key": "l1\nl2", "password": "pw"}}})
        if self.path == "/v1/kv1/a":
            return self.reply({"data": {"K": "v1"}})
        self.reply({}, 404)

    def do_POST(self):
        body = json.loads(self.rfile.read(int(self.headers.get("Content-Length", 0))) or b"{}")
        if self.path == "/v1/auth/jwt/login":
            ok = body == {"jwt": "oidc-jwt", "role": "role"}
            return self.reply({"auth": {"client_token": "vault-token"}} if ok else {}, 200 if ok else 400)
        if self.path == "/v1/auth/token/revoke-self":
            open(sys.argv[2], "a").write("revoked\n")
        self.reply({})

http.server.HTTPServer(("127.0.0.1", int(sys.argv[1])), Handler).serve_forever()
PY

port=18200
python3 "${work}/mock.py" "${port}" "${work}/revoked" &
server_pid=$!
for _ in $(seq 50); do curl -s "http://127.0.0.1:${port}/oidc" > /dev/null && break; sleep 0.1; done

run() { # run <export_env> <secrets>; prints the exit code
  : > "${work}/env"; : > "${work}/out"
  set +e
  GITHUB_ENV="${work}/env" GITHUB_OUTPUT="${work}/out" EXPORT_ENV="$1" VAULT_SECRETS="$2" \
    ACTIONS_ID_TOKEN_REQUEST_URL="http://127.0.0.1:${port}/oidc?x=1" ACTIONS_ID_TOKEN_REQUEST_TOKEN=t \
    VAULT_URL="http://127.0.0.1:${port}/" VAULT_ROLE=role VAULT_AUTH_PATH=jwt VAULT_AUDIENCE=aud \
    "${here}/import-secrets.sh" > "${work}/log" 2>&1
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
