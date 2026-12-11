# shellcheck shell=bash disable=SC2034,SC2154,SC2329 # sourced by install-tools.sh, which sets the variables and defines fetch/fail
T="$(rust_target gnu)"
URL="https://github.com/orhun/git-cliff/releases/download/v${VERSION}/git-cliff-${VERSION}-${T}.tar.gz"
SUM="sidecar:${URL}.sha512"
FORMAT=tar BINS=git-cliff
