#!/usr/bin/env bash
# Run from any directory with bash .github/actions/asdf-install-tooling/test.sh.
set -euo pipefail

HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ROOT="$(cd "$HERE/../../.." && pwd)"
mkdir -p "$ROOT/debug"
TEST_DIR="$(mktemp -d "$ROOT/debug/asdf-retry.XXXXXX")"
trap 'rm -rf "$TEST_DIR"' EXIT
export TEST_DIR

# Exercise the actual action steps, not a copy of the retry loops.
extract_step() {
  awk -v id="id: $1" '
    index($0, id) { step = 1 }
    step && /run: \|/ { script = 1; next }
    script && /^          env:/ { exit }
    script { sub(/^              /, ""); print }
  ' "$HERE/action.yml" > "$TEST_DIR/$2"
}
extract_step plugins-pin pin.sh
extract_step tools-plugins-install install.sh
printf 'golang 1.27.2\n' > "$TEST_DIR/.tool-versions"
PIN=a75b761963d8e6eda1a185c73476da8a75b8d300
PLUGIN_URL=https://github.com/asdf-community/asdf-golang
PLUGINS_LOCK="$TEST_DIR/plugins.lock"
ASDF_DATA_DIR="$TEST_DIR/asdf"
INPUTS_TOOL_VERSIONS_FILES="$TEST_DIR/.tool-versions"
export PIN PLUGIN_URL PLUGINS_LOCK ASDF_DATA_DIR INPUTS_TOOL_VERSIONS_FILES

# shellcheck disable=SC2329 # install.sh calls it through export -f
asdf() {
  [ "$1" = install ] || return 0
  local attempt
  attempt=$(($(wc -l < "$TEST_DIR/attempts") + 1))
  echo "$attempt" >> "$TEST_DIR/attempts"
  if [ "$TEST_MODE" = hang ]; then
    trap '' TERM
    while :; do command sleep 1; done
  fi
  if [ "$attempt" -lt "$SUCCESS_ON" ]; then
    echo 'failed to run download callback: exit status 56' >&2
    return 56
  fi
}
# shellcheck disable=SC2329 # install.sh calls it through export -f
git() {
  local dir="$ASDF_DATA_DIR/plugins/golang"
  case "$*" in
    "-C $dir rev-parse HEAD")
      [ -f "$TEST_DIR/head" ] && cat "$TEST_DIR/head"
      ;;
    "-C $dir status --porcelain")
      [ ! -f "$TEST_DIR/dirty" ] || cat "$TEST_DIR/dirty"
      ;;
    "clone --quiet --no-checkout $PLUGIN_URL $dir")
      local clone_attempt
      clone_attempt=$(($(wc -l < "$TEST_DIR/clone_attempts") + 1))
      echo "$clone_attempt" >> "$TEST_DIR/clone_attempts"
      if [ "$clone_attempt" -lt "$CLONE_SUCCESS_ON" ]; then
        echo "fatal: unable to access '$PLUGIN_URL/': Could not resolve host: github.com" >&2
        return 128
      fi
      mkdir -p "$dir"
      ;;
    "-C $dir checkout --quiet --detach $PIN")
      echo "$PIN" >> "$TEST_DIR/checkouts"
      ;;
    *)
      echo "unexpected: git $*" >&2
      return 99
      ;;
  esac
}
# shellcheck disable=SC2329 # install.sh calls it through export -f
timeout() {
  case "$*" in
    '--kill-after=30s 5m git clone '*)
      echo "$*" >> "$TEST_DIR/clone_timeouts"
      shift 2
      "$@"
      return
      ;;
    '--kill-after=30s 15m asdf install') ;;
    *) return 99 ;;
  esac
  echo "$*" >> "$TEST_DIR/timeouts"
  if [ "$TEST_MODE" = hang ]; then
    # Real process-group termination, with shorter durations only for the test.
    command timeout --kill-after=0.1s 0.1s bash -c 'asdf install'
  else
    asdf install
  fi
}
# shellcheck disable=SC2329 # install.sh calls it through export -f
sleep() { echo "$1" >> "$TEST_DIR/delays"; }
export -f asdf git timeout sleep

run_install() {
  local name
  for name in attempts timeouts delays clone_attempts clone_timeouts checkouts; do
    : > "$TEST_DIR/$name"
  done
  rm -rf "$ASDF_DATA_DIR" "$TEST_DIR/head" "$TEST_DIR/dirty"
  [ -z "${1:-}" ] || echo "$1" > "$TEST_DIR/head"
  [ -z "${EXTRA_PLUGIN:-}" ] || mkdir -p "$ASDF_DATA_DIR/plugins/$EXTRA_PLUGIN"
  [ -z "${DIRTY:-}" ] || echo "$DIRTY" > "$TEST_DIR/dirty"
  status=0
  { bash "$TEST_DIR/pin.sh" && bash "$TEST_DIR/install.sh"; } > "$TEST_DIR/output" 2>&1 || status=$?
}
count() { wc -l < "$TEST_DIR/$1" | tr -d ' '; }

printf 'golang %s master %s\n' "$PLUGIN_URL" "$PIN" > "$PLUGINS_LOCK"

check() {
  local name="$1" expected_status="$2" expected_attempts="$3" expected_delays="$4"
  run_install
  [ "$status" -eq "$expected_status" ]
  [ "$(count attempts)" -eq "$expected_attempts" ]
  [ "$(count timeouts)" -eq "$expected_attempts" ]
  [ "$(tr '\n' ' ' < "$TEST_DIR/delays")" = "$expected_delays" ]
  if [ "$expected_status" -ne 0 ]; then
    grep -q '::error::asdf install failed or timed out on three attempts' "$TEST_DIR/output"
    if grep -q '^+ cd -' "$TEST_DIR/output"; then
      echo 'FAIL: continued after the final install failure' >&2
      exit 1
    fi
  fi
  if [ "$TEST_MODE" = normal ] && [ "$SUCCESS_ON" -gt 1 ]; then
    grep -q 'failed to run download callback: exit status 56' "$TEST_DIR/output"
  fi
  echo "PASS: $name (exit $status, $expected_attempts attempts)"
}

export TEST_MODE=normal SUCCESS_ON=1 CLONE_SUCCESS_ON=1
check 'first-attempt success' 0 1 ''
[ "$(count clone_attempts)" -eq 1 ]
[ "$(count clone_timeouts)" -eq 1 ]
[ "$(cat "$TEST_DIR/checkouts")" = "$PIN" ]

check_clone() {
  local name="$1" expected_status="$2" expected_clones="$3" expected_delays="$4" expected_installs="$5"
  run_install
  [ "$status" -eq "$expected_status" ]
  [ "$(count clone_attempts)" -eq "$expected_clones" ]
  [ "$(count clone_timeouts)" -eq "$expected_clones" ]
  [ "$(count attempts)" -eq "$expected_installs" ]
  [ "$(tr '\n' ' ' < "$TEST_DIR/delays")" = "$expected_delays" ]
  if [ "$expected_status" -ne 0 ]; then
    grep -q '::error::Cloning asdf plugin golang failed or timed out on three attempts' "$TEST_DIR/output"
    [ "$(count checkouts)" -eq 0 ]
  else
    grep -q '::warning::Cloning asdf plugin golang failed or timed out (attempt 1/3' "$TEST_DIR/output"
    [ "$(cat "$TEST_DIR/checkouts")" = "$PIN" ]
  fi
  echo "PASS: $name (exit $status, $expected_clones clone attempts)"
}
export CLONE_SUCCESS_ON=2
check_clone 'plugin clone: one transient failure' 0 2 '10 ' 1
export CLONE_SUCCESS_ON=3
check_clone 'plugin clone: two transient failures' 0 3 '10 30 ' 1
export CLONE_SUCCESS_ON=4
check_clone 'plugin clone: persistent failure stops before install' 128 3 '10 30 ' 0
export CLONE_SUCCESS_ON=1

run_install "$PIN"
[ "$status" -eq 0 ]
[ "$(count clone_attempts)" -eq 0 ]
[ "$(count attempts)" -eq 1 ]
grep -q "Plugin golang already at $PIN" "$TEST_DIR/output"
echo 'PASS: plugin already at the pinned commit is not cloned again'

DIRTY=' M bin/install' run_install "$PIN"
[ "$status" -eq 0 ]
[ "$(count clone_attempts)" -eq 1 ]
[ "$(cat "$TEST_DIR/checkouts")" = "$PIN" ]
echo 'PASS: plugin at the pinned commit with changed files is cloned again'

run_install 0000000000000000000000000000000000000000
[ "$status" -eq 0 ]
[ "$(count clone_attempts)" -eq 1 ]
[ "$(cat "$TEST_DIR/checkouts")" = "$PIN" ]
echo 'PASS: plugin at another commit is cloned again at the pinned commit'

EXTRA_PLUGIN=stale run_install
[ "$status" -eq 0 ]
[ ! -e "$ASDF_DATA_DIR/plugins/stale" ]
[ -d "$ASDF_DATA_DIR/plugins/golang" ]
grep -q 'Removing asdf plugin stale, which no .tool-versions file names' "$TEST_DIR/output"
echo 'PASS: a restored plugin that no .tool-versions file names is removed'

printf 'python https://github.com/danhper/asdf-python master %s\n' "$PIN" > "$PLUGINS_LOCK"
run_install
[ "$status" -eq 1 ]
[ "$(count clone_attempts)" -eq 0 ]
[ "$(count attempts)" -eq 0 ]
grep -q "::error::asdf plugin golang has no pinned commit in $PLUGINS_LOCK" "$TEST_DIR/output"
echo 'PASS: a plugin without a pin stops before any clone or install'
printf 'golang %s master %s\n' "$PLUGIN_URL" "$PIN" > "$PLUGINS_LOCK"

export SUCCESS_ON=2
check 'one transient failure' 0 2 '10 '
export SUCCESS_ON=3
check 'two transient failures' 0 3 '10 30 '
export SUCCESS_ON=4
check 'persistent failure preserves error and exit status' 56 3 '10 30 '
export TEST_MODE=hang
check 'stalled process ignoring TERM is killed and retries stay bounded' 137 3 '10 30 '

# verify-tools.sh: a restored toolchain missing one pinned version must be reported.
unset -f asdf git timeout sleep
mkdir -p "$TEST_DIR/bin" "$TEST_DIR/data/installs/python/3.14.8"
cat > "$TEST_DIR/bin/asdf" <<'FAKE'
#!/usr/bin/env bash
[ "$1" = where ] && [ -d "$TEST_DIR/data/installs/$2/$3" ] && echo "$TEST_DIR/data/installs/$2/$3"
FAKE
chmod +x "$TEST_DIR/bin/asdf"
printf '# comment\npython 3.14.9\ngolang system\n' > "$TEST_DIR/.tool-versions"
verify() { PATH="$TEST_DIR/bin:$PATH" HOME="$TEST_DIR/home" INPUTS_TOOL_VERSIONS_FILES="$TEST_DIR/.tool-versions" bash "$HERE/verify-tools.sh"; }
out=$(verify) && { echo 'FAIL: missing python 3.14.9 not detected' >&2; exit 1; }
[ "$out" = 'python 3.14.9' ]
mkdir -p "$TEST_DIR/data/installs/python/3.14.9/bin"
py="$TEST_DIR/data/installs/python/3.14.9/bin/python"

# The ssl probe runs the fixture interpreter: ok passes, broken fails, purge removes it.
printf '#!/bin/sh\nexit 0\n' > "$py"; chmod +x "$py"
verify > /dev/null
PURGE_BROKEN=1 verify > /dev/null
[ -x "$py" ]
printf '#!/bin/sh\nexit 1\n' > "$py"
out=$(verify) && { echo 'FAIL: python without ssl not detected' >&2; exit 1; }
[ "$out" = 'python 3.14.9 (no ssl module)' ]
[ -x "$py" ]
out=$(PURGE_BROKEN=1 verify) && { echo 'FAIL: python without ssl not detected (purge)' >&2; exit 1; }
[ ! -e "$TEST_DIR/data/installs/python/3.14.9" ]
echo 'PASS: verify-tools reports missing versions and Python without ssl, and purges only on request'
