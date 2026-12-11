# shellcheck shell=bash disable=SC2034,SC2154,SC2329 # sourced by install-tools.sh, which sets the variables and defines fetch/fail
# Linux only: the macOS build is a .pkg that needs root, so use `brew install awscli` or the vendor .pkg there.
if [ "$OS" = darwin ]; then UNMANAGED="the macOS build is a signed .pkg that needs root: install it from https://docs.aws.amazon.com/cli/latest/userguide/getting-started-install.html"; fi
URL="https://awscli.amazonaws.com/awscli-exe-linux-${MACHINE}-${VERSION}.zip"
SUM="none:AWS publishes only a GPG signature for this zip"
FORMAT=custom BINS="bin/aws"
install_custom() { # $1 = install dir
  local tmp; tmp="$(mktemp -d)"
  fetch "$URL" "$tmp/awscli.zip"
  unzip -q "$tmp/awscli.zip" -d "$tmp"
  "$tmp/aws/install" --install-dir "$1/aws-cli" --bin-dir "$1/bin" > /dev/null
  rm -rf "$tmp"
}
