# shellcheck shell=bash disable=SC2034,SC2154,SC2329 # sourced by install-tools.sh, which sets the variables and defines fetch/fail
case "$OS-$ARCH" in
  linux-amd64) T=x86_64-unknown-linux-musl ;; linux-arm64) T=aarch64-unknown-linux-musl ;;
  darwin-amd64) T=x86_64-apple-darwin ;; darwin-arm64) T=aarch64-apple-darwin ;;
esac
URL="https://github.com/casey/just/releases/download/${VERSION}/just-${VERSION}-${T}.tar.gz"
SUM="list:https://github.com/casey/just/releases/download/${VERSION}/SHA256SUMS"
FORMAT=tar BINS=just
