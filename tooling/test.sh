#!/usr/bin/env bash
# Tests of install-tools.sh. Offline by default (file:// fixtures); --urls also checks that every
# real tool definition still resolves on this platform (network).
set -euo pipefail

HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT

fail() { echo "FAIL: $*" >&2; exit 1; }

if [ "${1:-}" = --urls ]; then
  "$HERE/install-tools.sh" -f "$HERE/tests/tools.tool-versions" --check-urls
  exit 0
fi

# Fixture tool "hello": a script served as a file:// asset with a checksum list.
mkdir -p "$TMP/defs" "$TMP/assets"
printf '#!/bin/sh\necho hello\n' > "$TMP/assets/hello"
good="$(shasum -a 256 "$TMP/assets/hello" | awk '{print $1}')"
printf '%s  hello\n' "$good" > "$TMP/assets/sums-good"
printf '%s  hello\n' "$(printf 0%.0s {1..64})" > "$TMP/assets/sums-bad"
cat > "$TMP/defs/hello.sh" <<DEF
URL="file://$TMP/assets/hello"
SUM="\${HELLO_SUM:-list:file://$TMP/assets/sums-good}"
FORMAT=raw BINS=hello
DEF
printf 'hello 1.0.0\n' > "$TMP/tv"
printf 'FORMAT=raw BINS="hello:hi"\nURL="file://%s/assets/hello"\nSUM="none:test"\n' "$TMP" > "$TMP/defs/renamed.sh"
printf 'renamed 1.0.0\n' > "$TMP/tv-renamed"
printf 'hello 2.0.0\n' > "$TMP/tv2"
run() { CAMUNDA_TOOLS_DEFS="$TMP/defs" CAMUNDA_TOOLS_DIR="$TMP/root" "$HERE/install-tools.sh" "$@"; }

run -f "$TMP/tv" > /dev/null 2>&1 || fail "install with a good checksum"
[ "$("$TMP/root/bin/hello")" = hello ] || fail "installed binary does not run"

run -f "$TMP/tv-renamed" > /dev/null 2>&1
[ "$("$TMP/root/bin/hi")" = hello ] || fail "name:linkname did not link under the new name"

rm -rf "$TMP/root"
if HELLO_SUM="list:file://$TMP/assets/sums-bad" run -f "$TMP/tv" > /dev/null 2>&1; then fail "a wrong checksum was accepted"; fi
[ ! -e "$TMP/root/bin/hello" ] || fail "a rejected download was linked"

printf 'deadbeef  other\n' > "$TMP/assets/sums-missing"
rm -rf "$TMP/root"
if HELLO_SUM="list:file://$TMP/assets/sums-missing" run -f "$TMP/tv" > /dev/null 2>&1; then fail "a checksum list without the asset downgraded to TLS only"; fi

run_none() { HELLO_SUM="none:test" run "$@"; }
out="$(run_none -f "$TMP/tv" 2>&1)"
case "$out" in *'no checksum to verify'*) ;; *) fail "no warning without a checksum" ;; esac
rm -rf "$TMP/root"
if HELLO_SUM="none:test" CAMUNDA_TOOLS_REQUIRE_CHECKSUM=1 run -f "$TMP/tv" > /dev/null 2>&1; then fail "REQUIRE_CHECKSUM did not refuse"; fi

rm -rf "$TMP/root"
run -f "$TMP/tv" -f "$TMP/tv2" > /dev/null 2>&1
[ -d "$TMP/root/installs/hello" ] || fail "no install directory"

printf 'hello system\n' > "$TMP/tv-system"
rm -rf "$TMP/root"
run -f "$TMP/tv-system" > /dev/null 2>&1
[ ! -e "$TMP/root/bin/hello" ] || fail "system pin was installed"

printf '../../etc 1.0.0\n' > "$TMP/tv-traversal"
if run -f "$TMP/tv-traversal" > /dev/null 2>&1; then fail "a path in the tool name was accepted"; fi
printf 'hello ../1.0\n' > "$TMP/tv-badver"
if run -f "$TMP/tv-badver" > /dev/null 2>&1; then fail "a path in the version was accepted"; fi

printf 'nosuchtool 1.0.0\n' > "$TMP/tv-unknown"
if run -f "$TMP/tv-unknown" > /dev/null 2>&1; then fail "an unknown tool was accepted"; fi

# Pre-commit hook scripts that need no external tool.
H="$HERE/../pre_commit_hooks"
printf 'a  \nb\n\n\n' > "$TMP/t.txt"
"$H/file_checks.py" trailing-whitespace "$TMP/t.txt" > /dev/null && fail "trailing-whitespace did not report a fix"
"$H/file_checks.py" end-of-file-fixer "$TMP/t.txt" > /dev/null && fail "end-of-file-fixer did not report a fix"
[ "$(od -An -c "$TMP/t.txt" | tr -d ' ')" = 'a\nb\n' ] || fail "files were not fixed"
"$H/file_checks.py" trailing-whitespace "$TMP/t.txt" > /dev/null || fail "a clean file was reported"
printf '{"a": 1' > "$TMP/bad.json"
"$H/file_checks.py" check-json "$TMP/bad.json" > /dev/null && fail "invalid JSON was accepted"
printf 'feat(x): ok\n' > "$TMP/m1"
printf 'feat: no scope\n' > "$TMP/m2"
"$H/conventional_commit.py" --strict --force-scope "$TMP/m1" || fail "valid commit message refused"
"$H/conventional_commit.py" --strict --force-scope "$TMP/m2" > /dev/null && fail "missing scope accepted"
"$H/conventional_commit.py" "$TMP/m2" || fail "scope is optional without --force-scope"

# More hook cases: one pass and one fail each, for the hooks that need no external tool.
printf 'BEGIN %s PRIVATE KEY\n' RSA > "$TMP/key.pem"
printf 'hello\n' > "$TMP/clean.txt"
"$H/file_checks.py" detect-private-key "$TMP/key.pem" > /dev/null && fail "private key accepted"
"$H/file_checks.py" detect-private-key "$TMP/clean.txt" > /dev/null || fail "clean file refused"
head -c 2048 /dev/zero > "$TMP/big.bin"
"$H/file_checks.py" check-added-large-files --enforce-all --maxkb=1 "$TMP/big.bin" > /dev/null && fail "large file accepted"
"$H/file_checks.py" check-added-large-files --enforce-all --maxkb=4 "$TMP/big.bin" > /dev/null || fail "small file refused"
printf '{"a": 1}' > "$TMP/ok.json"
"$H/file_checks.py" check-json "$TMP/ok.json" > /dev/null || fail "valid JSON refused"
printf '[a\n' > "$TMP/bad.toml"
"$H/file_checks.py" check-toml "$TMP/bad.toml" > /dev/null && fail "invalid TOML accepted"
ln -s "$TMP/missing" "$TMP/dangling"
"$H/file_checks.py" check-symlinks "$TMP/dangling" > /dev/null && fail "broken symlink accepted"
if command -v gofmt > /dev/null; then
  printf 'package a\nfunc  f(){}\n' > "$TMP/a.go"
  "$H/go_hooks.sh" fmt "$TMP/a.go" > /dev/null && fail "go-fmt did not report a fix"
  "$H/go_hooks.sh" fmt "$TMP/a.go" > /dev/null || fail "go-fmt reported a clean file"
fi

# yamlfmt keeps the layout of the replaced hook: 4-space mappings, dashes offset by 4, `---` start.
if python3 -m venv "$TMP/venv" > /dev/null 2>&1 && "$TMP/venv/bin/pip" install --quiet ruamel.yaml==0.17.21 > /dev/null 2>&1; then
  printf 'a:\n  b:\n  - x: 1  # keep\n    y: "q"\n  - z\n' > "$TMP/in.yml"
  printf -- '---\na:\n    b:\n        - x: 1 # keep\n          y: q\n        - z\n' > "$TMP/want.yml"
  "$TMP/venv/bin/python" "$HERE/yamlfmt.py" "$TMP/in.yml"
  cmp -s "$TMP/in.yml" "$TMP/want.yml" || fail "yamlfmt output differs from the golden file"
fi

echo "ok"
