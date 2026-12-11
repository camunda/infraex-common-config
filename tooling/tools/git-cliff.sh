# shellcheck shell=bash disable=SC2034,SC2154,SC2329 # sourced by install-tools.sh, which sets the variables and defines fetch/fail
case "$OS-$ARCH" in
  linux-amd64) T=x86_64-unknown-linux-gnu ;; linux-arm64) T=aarch64-unknown-linux-gnu ;;
  darwin-amd64) T=x86_64-apple-darwin ;; darwin-arm64) T=aarch64-apple-darwin ;;
esac
URL="https://github.com/orhun/git-cliff/releases/download/v${VERSION}/git-cliff-${VERSION}-${T}.tar.gz"
SUM="sidecar:${URL}.sha512"
FORMAT=tar BINS=git-cliff
