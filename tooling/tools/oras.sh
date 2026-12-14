# shellcheck shell=bash disable=SC2034,SC2154,SC2329 # sourced by install-tools.sh, which sets the variables and defines fetch/fail
URL="https://github.com/oras-project/oras/releases/download/v${VERSION}/oras_${VERSION}_${OS}_${ARCH}.tar.gz"
SUM="list:https://github.com/oras-project/oras/releases/download/v${VERSION}/oras_${VERSION}_checksums.txt"
FORMAT=tar BINS=oras
