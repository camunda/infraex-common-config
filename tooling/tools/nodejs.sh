# shellcheck shell=bash disable=SC2034,SC2154,SC2329 # sourced by install-tools.sh, which sets the variables and defines fetch/fail
[ "$ARCH" = amd64 ] && N=x64 || N=arm64
URL="https://nodejs.org/dist/v${VERSION}/node-v${VERSION}-${OS}-${N}.tar.gz"
SUM="list:https://nodejs.org/dist/v${VERSION}/SHASUMS256.txt"
FORMAT=tar STRIP=1 BINS="bin/node bin/npm bin/npx"
BIN_DIR_ON_PATH=1 # npm install -g writes next to node
