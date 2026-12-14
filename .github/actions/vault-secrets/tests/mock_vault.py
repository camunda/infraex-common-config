import http.server
import json
import sys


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
            return self.reply({"data": {"data": {"K": "v2", "multi-line.key": "l1\nl2", "password": "pw", "tricky": 'q"u\\o%25te\r\nline2'}}})
        if self.path == "/v1/kv1/a":
            return self.reply({"data": {"K": "v1"}})
        self.reply({}, 404)

    def do_POST(self):
        body = json.loads(self.rfile.read(int(self.headers.get("Content-Length", 0))) or b"{}")
        if self.path == "/v1/auth/jwt/login":
            ok = body == {"jwt": "oidc-jwt", "role": "role"}
            return self.reply({"auth": {"client_token": "vault-token"}} if ok else {}, 200 if ok else 400)
        if self.path == "/v1/auth/token/revoke-self":
            with open(sys.argv[2], "a") as revoked:
                revoked.write("revoked\n")
        self.reply({})

http.server.HTTPServer(("127.0.0.1", int(sys.argv[1])), Handler).serve_forever()
