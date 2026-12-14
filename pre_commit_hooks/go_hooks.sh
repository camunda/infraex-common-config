#!/usr/bin/env bash
# Go hooks, equivalent to tekwizely/pre-commit-golang's go-fmt and go-mod-tidy.
#
#   go_hooks.sh fmt FILE...      gofmt -l -w on the changed .go files
#   go_hooks.sh mod-tidy FILE... go mod tidy in the module of each changed go.mod/go.sum/.go file
set -uo pipefail

cmd="${1:?usage: go_hooks.sh fmt|mod-tidy FILE...}"
shift

case "$cmd" in
  fmt)
    [ $# -gt 0 ] || exit 0
    changed="$(gofmt -l -w "$@")" || exit 1
    [ -z "$changed" ] || { echo "$changed"; exit 1; }
    ;;
  mod-tidy)
    status=0
    while IFS= read -r dir; do
      [ -n "$dir" ] || continue
      (cd "$dir" && go mod tidy) || status=1
    done < <(
      for f in "$@"; do
        d="$(dirname "$f")"
        while [ "$d" != "." ] && [ "$d" != "/" ] && [ ! -f "$d/go.mod" ]; do d="$(dirname "$d")"; done
        [ -f "$d/go.mod" ] && echo "$d"
      done | sort -u
    )
    exit "$status"
    ;;
  *) echo "unknown command: $cmd" >&2; exit 2 ;;
esac
