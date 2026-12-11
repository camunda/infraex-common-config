# shellcheck shell=bash disable=SC2034,SC2154,SC2329 # sourced by install-tools.sh, which sets the variables and defines fetch/fail
OSC="$(printf '%s' "$OS" | awk '{print toupper(substr($0,1,1)) substr($0,2)}')"
case "$OS-$ARCH" in darwin-*) M=all ;; linux-amd64) M=x86_64 ;; linux-arm64) M=arm64 ;; esac
URL="https://github.com/goreleaser/goreleaser/releases/download/v${VERSION}/goreleaser_${OSC}_${M}.tar.gz"
SUM="list:https://github.com/goreleaser/goreleaser/releases/download/v${VERSION}/checksums.txt"
FORMAT=tar BINS=goreleaser
