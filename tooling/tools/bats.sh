# shellcheck shell=bash disable=SC2034,SC2154,SC2329 # sourced by install-tools.sh, which sets the variables and defines fetch/fail
URL="https://github.com/bats-core/bats-core/archive/refs/tags/v${VERSION}.tar.gz"
ASSET="bats-core-${VERSION}.tar.gz"
SUM="none:bats-core publishes no checksum for the source archive"
FORMAT=custom BINS="bats"
install_custom() { # $1 = install dir
  local tmp; tmp="$(mktemp -d)"
  fetch "$URL" "$tmp/bats.tar.gz"
  tar -xzf "$tmp/bats.tar.gz" -C "$tmp"
  "$tmp/bats-core-${VERSION}/install.sh" "$1" > /dev/null
  rm -rf "$tmp"
}
