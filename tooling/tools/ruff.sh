# shellcheck shell=bash disable=SC2034,SC2154,SC2329 # sourced by install-tools.sh, which sets the variables and defines fetch/fail
URL="https://github.com/astral-sh/ruff/releases/download/${VERSION}/ruff-$(rust_target gnu).tar.gz"
SUM="sidecar:${URL}.sha256"
FORMAT=tar BINS=ruff
