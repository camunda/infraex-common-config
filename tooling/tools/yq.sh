# shellcheck shell=bash disable=SC2034,SC2154,SC2329 # sourced by install-tools.sh, which sets the variables and defines fetch/fail
URL="https://github.com/mikefarah/yq/releases/download/v${VERSION}/yq_${OS}_${ARCH}"
# One checksums file with every hash type in a fixed order; column 19 is SHA-256 (see checksums_hashes_order).
SUM="listcol:19:https://github.com/mikefarah/yq/releases/download/v${VERSION}/checksums"
FORMAT=raw BINS=yq
