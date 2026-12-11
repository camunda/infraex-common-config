#!/usr/bin/env bash
# Terraform hooks that run a pinned tool once per directory holding changed files.
#
#   terraform_hooks.sh fmt|tflint|docs [--args=<tool arg>]... FILE...
#
# --args=... is passed to the tool, and __GIT_WORKING_DIR__ expands to the repository root, as in
# antonbabenko/pre-commit-terraform, so a hook entry can move over without rewriting its args.
set -uo pipefail

cmd="${1:?usage: terraform_hooks.sh fmt|tflint|docs [--args=ARG]... FILE...}"
shift
tool_args=()
dirs=()
for a in "$@"; do
  case "$a" in
    --args=*) tool_args+=("${a#--args=}") ;;
    *) dirs+=("$(dirname "$a")") ;;
  esac
done
root="$(git rev-parse --show-toplevel)"
tool_args=("${tool_args[@]/__GIT_WORKING_DIR__/$root}")

status=0
# Sorted unique, one run per directory.
while IFS= read -r dir; do
  [ -n "$dir" ] || continue
  case "$cmd" in
    fmt) terraform fmt "${tool_args[@]}" "$dir" > /dev/null || status=1 ;;
    docs) terraform-docs "${tool_args[@]}" "$dir" > /dev/null || status=1 ;;
    tflint)
      # tflint resolves relative config paths and modules from its working directory.
      # Like the replaced hook, install the plugins named in the tflint config before the run.
      (cd "$dir" && tflint --init "${tool_args[@]}" > /dev/null && tflint "${tool_args[@]}") || status=1
      ;;
    *) echo "unknown command: $cmd" >&2; exit 2 ;;
  esac
done < <(printf '%s\n' "${dirs[@]}" | sort -u)

exit "$status"
