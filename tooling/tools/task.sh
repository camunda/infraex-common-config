# shellcheck shell=bash disable=SC2034,SC2154,SC2329 # sourced by install-tools.sh, which sets the variables and defines fetch/fail
URL="https://github.com/go-task/task/releases/download/v${VERSION}/task_${OS}_${ARCH}.tar.gz"
SUM="list:https://github.com/go-task/task/releases/download/v${VERSION}/task_checksums.txt"
FORMAT=tar BINS=task
