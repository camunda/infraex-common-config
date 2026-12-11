# shellcheck shell=bash disable=SC2034,SC2154,SC2329 # sourced by install-tools.sh, which sets the variables and defines fetch/fail
URL="https://github.com/FiloSottile/mkcert/releases/download/v${VERSION}/mkcert-v${VERSION}-${OS}-${ARCH}"
SUM="none:mkcert publishes no checksum file"
FORMAT=raw BINS=mkcert
