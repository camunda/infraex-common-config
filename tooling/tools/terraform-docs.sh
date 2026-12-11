# shellcheck shell=bash disable=SC2034,SC2154,SC2329 # sourced by install-tools.sh, which sets the variables and defines fetch/fail
URL="https://github.com/terraform-docs/terraform-docs/releases/download/v${VERSION}/terraform-docs-v${VERSION}-${OS}-${ARCH}.tar.gz"
SUM="list:https://github.com/terraform-docs/terraform-docs/releases/download/v${VERSION}/terraform-docs-v${VERSION}.sha256sum"
FORMAT=tar BINS=terraform-docs
