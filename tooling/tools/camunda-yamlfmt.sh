# shellcheck shell=bash disable=SC2034,SC2154,SC2329 # sourced by install-tools.sh, which sets the variables and defines fetch/fail
# Camunda-owned formatter (tooling/yamlfmt.py). The pinned version is the ruamel.yaml release it runs on;
# 0.17.21 is the last one the jumanjihouse hook allowed, so existing formatting stays stable.
PKG=ruamel.yaml FORMAT=custom BINS="yamlfmt"
install_custom() { # $1 = install dir
  command -v python3 > /dev/null || fail "camunda-yamlfmt needs python3 on PATH"
  python3 -m venv "$1/venv"
  "$1/venv/bin/pip" install --quiet --disable-pip-version-check "ruamel.yaml==${VERSION}"
  mkdir -p "$1/bin"
  cp "$HERE/yamlfmt.py" "$1/yamlfmt.py"
  printf '#!/bin/sh\nexec %s %s "$@"\n' "$1/venv/bin/python" "$1/yamlfmt.py" > "$1/bin/yamlfmt"
  chmod +x "$1/bin/yamlfmt"
}
