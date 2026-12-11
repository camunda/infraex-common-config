# shellcheck shell=bash disable=SC2034,SC2154,SC2329 # sourced by install-tools.sh, which sets the variables and defines fetch/fail
URL="https://kind.sigs.k8s.io/dl/v${VERSION}/kind-${OS}-${ARCH}"
SUM="sidecar:${URL}.sha256sum"
FORMAT=raw BINS=kind
