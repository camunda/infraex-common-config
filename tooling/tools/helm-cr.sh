# shellcheck shell=bash disable=SC2034,SC2154,SC2329 # sourced by install-tools.sh, which sets the variables and defines fetch/fail
URL="https://github.com/helm/chart-releaser/releases/download/v${VERSION}/chart-releaser_${VERSION}_${OS}_${ARCH}.tar.gz"
SUM="none:chart-releaser publishes only cosign signatures"
FORMAT=tar BINS="cr:helm-cr"
