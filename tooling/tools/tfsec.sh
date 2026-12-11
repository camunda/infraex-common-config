# shellcheck shell=bash disable=SC2034,SC2154,SC2329 # sourced by install-tools.sh, which sets the variables and defines fetch/fail
URL="https://github.com/aquasecurity/tfsec/releases/download/v${VERSION}/tfsec-${OS}-${ARCH}"
SUM="list:https://github.com/aquasecurity/tfsec/releases/download/v${VERSION}/tfsec_checksums.txt"
FORMAT=raw BINS=tfsec
