# shellcheck shell=bash disable=SC2034,SC2154,SC2329 # sourced by install-tools.sh, which sets the variables and defines fetch/fail
[ "$OS" = darwin ] && J=macos || J=linux
URL="https://github.com/jqlang/jq/releases/download/jq-${VERSION}/jq-${J}-${ARCH}"
SUM="list:https://github.com/jqlang/jq/releases/download/jq-${VERSION}/sha256sum.txt"
FORMAT=raw BINS=jq
