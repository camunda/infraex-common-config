# shellcheck shell=bash disable=SC2034,SC2154,SC2329 # sourced by install-tools.sh, which sets the variables and defines fetch/fail
URL="https://go.dev/dl/go${VERSION}.${OS}-${ARCH}.tar.gz"
SUM="sidecar:https://dl.google.com/go/go${VERSION}.${OS}-${ARCH}.tar.gz.sha256"
FORMAT=tar BINS="go/bin/go go/bin/gofmt"
