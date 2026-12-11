# shellcheck shell=bash disable=SC2034,SC2154,SC2329 # sourced by install-tools.sh, which sets the variables and defines fetch/fail
T="$(rust_target gnu)"
URL="https://github.com/zizmorcore/zizmor/releases/download/v${VERSION}/zizmor-${T}.tar.gz"
SUM="none:zizmor publishes no checksum file"
FORMAT=tar BINS=zizmor
