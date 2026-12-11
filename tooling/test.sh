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
printf 'hello 2.0.0\n' > "$TMP/tv2"
run() { CAMUNDA_TOOLS_DEFS="$TMP/defs" CAMUNDA_TOOLS_DIR="$TMP/root" "$HERE/install-tools.sh" "$@"; }

run -f "$TMP/tv" > /dev/null 2>&1 || fail "install with a good checksum"
[ "$("$TMP/root/bin/hello")" = hello ] || fail "installed binary does not run"

rm -rf "$TMP/root"
if HELLO_SUM="list:file://$TMP/assets/sums-bad" run -f "$TMP/tv" > /dev/null 2>&1; then fail "a wrong checksum was accepted"; fi
[ ! -e "$TMP/root/bin/hello" ] || fail "a rejected download was linked"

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

printf 'nosuchtool 1.0.0\n' > "$TMP/tv-unknown"
if run -f "$TMP/tv-unknown" > /dev/null 2>&1; then fail "an unknown tool was accepted"; fi

echo "ok"
