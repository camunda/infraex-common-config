# shellcheck shell=bash disable=SC2034,SC2154,SC2329 # sourced by install-tools.sh, which sets the variables and defines fetch/fail
T="$(rust_target gnu)"
URL="https://github.com/dandavison/delta/releases/download/${VERSION}/delta-${VERSION}-${T}.tar.gz"
SUM="none:delta publishes no checksum file"
FORMAT=tar BINS=delta
