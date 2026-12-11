# shellcheck shell=bash disable=SC2034,SC2154,SC2329 # sourced by install-tools.sh, which sets the variables and defines fetch/fail
URL="https://github.com/helm/chart-testing/releases/download/v${VERSION}/chart-testing_${VERSION}_${OS}_${ARCH}.tar.gz"
SUM="list:https://github.com/helm/chart-testing/releases/download/v${VERSION}/checksums.txt"
FORMAT=tar BINS="ct"
