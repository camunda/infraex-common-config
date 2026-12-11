# shellcheck shell=bash disable=SC2034,SC2154,SC2329 # sourced by install-tools.sh, which sets the variables and defines fetch/fail
# camunda/crev is its own installer: the repository is an asdf-style plugin whose bin/install
# builds the binary with Go. Run it directly, without asdf, then point CREV_HOME at the result.
SUM="none:git tag, no checksum"
FORMAT=custom BINS="wrapper/crev"
install_custom() { # $1 = install dir
  command -v go > /dev/null || fail "crev needs go on PATH (pin golang in .tool-versions)"
  command -v git > /dev/null || fail "crev needs git on PATH"
  local tmp; tmp="$(mktemp -d)"
  git clone --quiet --branch "v${VERSION}" --depth 1 https://github.com/camunda/crev "$tmp/src" 2> /dev/null \
    || git clone --quiet --branch "${VERSION}" --depth 1 https://github.com/camunda/crev "$tmp/src"
  mkdir -p "$tmp/download"
  mv "$tmp/src" "$tmp/download/src"
  ASDF_INSTALL_TYPE=version ASDF_INSTALL_VERSION="$VERSION" ASDF_DOWNLOAD_PATH="$tmp/download" \
    ASDF_INSTALL_PATH="$1/crev-home" "$tmp/download/src/bin/install"
  # The binary finds agents/, hooks/ and the rubric through CREV_HOME, so link a wrapper, not the binary.
  mkdir -p "$1/wrapper"
  printf '#!/bin/sh\nCREV_HOME=%s exec %s/bin/crev "$@"\n' "$1/crev-home" "$1/crev-home" > "$1/wrapper/crev"
  chmod +x "$1/wrapper/crev"
  rm -rf "$tmp"
}
