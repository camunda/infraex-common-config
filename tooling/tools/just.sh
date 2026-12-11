# shellcheck shell=bash disable=SC2034,SC2154,SC2329 # sourced by install-tools.sh, which sets the variables and defines fetch/fail
T="$(rust_target musl)"
URL="https://github.com/casey/just/releases/download/${VERSION}/just-${VERSION}-${T}.tar.gz"
SUM="list:https://github.com/casey/just/releases/download/${VERSION}/SHA256SUMS"
FORMAT=tar BINS=just
