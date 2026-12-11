# shellcheck shell=bash disable=SC2034,SC2154,SC2329 # sourced by install-tools.sh, which sets the variables and defines fetch/fail
URL="https://get.helm.sh/helm-v${VERSION}-${OS}-${ARCH}.tar.gz"
SUM="sidecar:${URL}.sha256sum"
FORMAT=tar BINS=helm
