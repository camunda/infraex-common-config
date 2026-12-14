# shellcheck shell=bash disable=SC2034,SC2154,SC2329 # sourced by install-tools.sh, which sets the variables and defines fetch/fail
URL="https://dl.k8s.io/release/v${VERSION}/bin/${OS}/${ARCH}/kubectl"
SUM="sidecar:${URL}.sha256"
FORMAT=raw BINS=kubectl
