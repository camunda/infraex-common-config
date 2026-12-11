# shellcheck shell=bash disable=SC2034,SC2154,SC2329 # sourced by install-tools.sh, which sets the variables and defines fetch/fail
[ "$OS" = darwin ] && H=macos || H=linux
URL="https://github.com/hadolint/hadolint/releases/download/v${VERSION}/hadolint-${H}-${MACHINE/aarch64/arm64}"
SUM="list:https://github.com/hadolint/hadolint/releases/download/v${VERSION}/checksums.sha256"
FORMAT=raw BINS=hadolint
