# shellcheck shell=bash disable=SC2034,SC2154,SC2329 # sourced by install-tools.sh, which sets the variables and defines fetch/fail
URL="https://github.com/terraform-linters/tflint/releases/download/v${VERSION}/tflint_${OS}_${ARCH}.zip"
SUM="list:https://github.com/terraform-linters/tflint/releases/download/v${VERSION}/checksums.txt"
FORMAT=zip BINS=tflint
