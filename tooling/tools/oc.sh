# shellcheck shell=bash disable=SC2034,SC2154,SC2329 # sourced by install-tools.sh, which sets the variables and defines fetch/fail
[ "$OS" = darwin ] && O=mac || O=linux
[ "$ARCH" = arm64 ] && S=-arm64 || S=
URL="https://mirror.openshift.com/pub/openshift-v4/clients/ocp/${VERSION}/openshift-client-${O}${S}-${VERSION}.tar.gz"
SUM="list:https://mirror.openshift.com/pub/openshift-v4/clients/ocp/${VERSION}/sha256sum.txt"
FORMAT=tar BINS="oc"
