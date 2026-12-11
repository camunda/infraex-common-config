# shellcheck shell=bash disable=SC2034,SC2154,SC2329 # sourced by install-tools.sh, which sets the variables and defines fetch/fail
URL="https://github.com/direnv/direnv/releases/download/v${VERSION}/direnv.${OS}-${ARCH}"
SUM="none:direnv publishes no checksum file"
FORMAT=raw BINS=direnv
