# shellcheck shell=bash disable=SC2034,SC2154,SC2329 # sourced by install-tools.sh, which sets the variables and defines fetch/fail
[ "$OS" = darwin ] && GO=osx || GO=linux
URL="https://github.com/fullstorydev/grpcurl/releases/download/v${VERSION}/grpcurl_${VERSION}_${GO}_${MACHINE/aarch64/arm64}.tar.gz"
SUM="list:https://github.com/fullstorydev/grpcurl/releases/download/v${VERSION}/grpcurl_${VERSION}_checksums.txt"
FORMAT=tar BINS=grpcurl
