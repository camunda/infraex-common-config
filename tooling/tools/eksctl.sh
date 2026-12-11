# shellcheck shell=bash disable=SC2034,SC2154,SC2329 # sourced by install-tools.sh, which sets the variables and defines fetch/fail
OSC="$(printf '%s' "$OS" | awk '{print toupper(substr($0,1,1)) substr($0,2)}')"
URL="https://github.com/eksctl-io/eksctl/releases/download/v${VERSION}/eksctl_${OSC}_${ARCH}.tar.gz"
SUM="list:https://github.com/eksctl-io/eksctl/releases/download/v${VERSION}/eksctl_checksums.txt"
FORMAT=tar BINS=eksctl
