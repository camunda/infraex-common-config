# shellcheck shell=bash disable=SC2034,SC2154,SC2329 # sourced by install-tools.sh, which sets the variables and defines fetch/fail
URL="https://releases.hashicorp.com/vault/${VERSION}/vault_${VERSION}_${OS}_${ARCH}.zip"
SUM="list:https://releases.hashicorp.com/vault/${VERSION}/vault_${VERSION}_SHA256SUMS"
FORMAT=zip BINS=vault
