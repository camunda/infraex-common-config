# shellcheck shell=bash disable=SC2034,SC2154,SC2329 # sourced by install-tools.sh, which sets the variables and defines fetch/fail
URL="https://github.com/eksctl-io/eksctl/releases/download/v${VERSION}/eksctl_${OS_CAP}_${ARCH}.tar.gz"
SUM="list:https://github.com/eksctl-io/eksctl/releases/download/v${VERSION}/eksctl_checksums.txt"
FORMAT=tar BINS=eksctl
