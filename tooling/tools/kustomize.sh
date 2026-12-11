# shellcheck shell=bash disable=SC2034,SC2154,SC2329 # sourced by install-tools.sh, which sets the variables and defines fetch/fail
URL="https://github.com/kubernetes-sigs/kustomize/releases/download/kustomize%2Fv${VERSION}/kustomize_v${VERSION}_${OS}_${ARCH}.tar.gz"
ASSET="kustomize_v${VERSION}_${OS}_${ARCH}.tar.gz"
SUM="list:https://github.com/kubernetes-sigs/kustomize/releases/download/kustomize%2Fv${VERSION}/checksums.txt"
FORMAT=tar BINS=kustomize
