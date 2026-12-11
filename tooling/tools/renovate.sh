# shellcheck shell=bash disable=SC2034,SC2154,SC2329 # sourced by install-tools.sh, which sets the variables and defines fetch/fail
# Provides renovate-config-validator, the check the pre-commit hook runs.
PKG=renovate FORMAT=npm BINS="renovate renovate-config-validator"
