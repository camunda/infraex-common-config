# shellcheck shell=bash disable=SC2034,SC2154,SC2329 # sourced by install-tools.sh, which sets the variables and defines fetch/fail
[ "$ARCH" = arm64 ] && M=aarch64 || M=x86_64
URL="https://github.com/koalaman/shellcheck/releases/download/v${VERSION}/shellcheck-v${VERSION}.${OS}.${M}.tar.xz"
SUM="none:shellcheck publishes no checksum file"
FORMAT=tar BINS=shellcheck
