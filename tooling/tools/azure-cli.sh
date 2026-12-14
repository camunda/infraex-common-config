# shellcheck shell=bash disable=SC2034,SC2154,SC2329 # sourced by install-tools.sh, which sets the variables and defines fetch/fail
# Microsoft ships azure-cli on PyPI as the same wheel the apt/brew packages bundle.
PKG=azure-cli FORMAT=pip BINS=az
