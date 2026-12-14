#!/usr/bin/env bash
# Terraform hooks that run a pinned tool once per directory holding changed files.
#
#   terraform_hooks.sh fmt|tflint|docs [--args=<tool arg>]... [--hook-config=<option>=<value>]... FILE...
#
# --args=... is passed to the tool, and __GIT_WORKING_DIR__ expands to the repository root, as in
# antonbabenko/pre-commit-terraform, so a hook entry can move over without rewriting its args.
# For `docs`, --hook-config understands --path-to-file (default README.md),
# --create-file-if-not-exist and --add-to-existing-file, with the same meaning as upstream.
set -o pipefail

cmd="${1:?usage: terraform_hooks.sh fmt|tflint|docs [--args=ARG]... FILE...}"
shift
tool_args=()
dirs=()
output_file=README.md
create_file=false
add_to_existing=false
for a in "$@"; do
  case "$a" in
    --args=*) tool_args+=("${a#--args=}") ;;
    --hook-config=--path-to-file=*) output_file="${a#--hook-config=--path-to-file=}" ;;
    --hook-config=--create-file-if-not-exist=*) create_file="${a#--hook-config=--create-file-if-not-exist=}" ;;
    --hook-config=--add-to-existing-file=*) add_to_existing="${a#--hook-config=--add-to-existing-file=}" ;;
    --hook-config=*) echo "terraform_hooks.sh: ignoring unsupported ${a}" >&2 ;;
    *) dirs+=("$(dirname "$a")") ;;
  esac
done
root="$(git rev-parse --show-toplevel)"
tool_args=("${tool_args[@]/__GIT_WORKING_DIR__/$root}")

docs() { # dir; runs inside the directory
  local begin='<!-- BEGIN_TF_DOCS -->' end='<!-- END_TF_DOCS -->' args=() have_config=false a
  for a in "${tool_args[@]}"; do
    case "$a" in
      --config=/*) have_config=true ;;
      # A relative --config path is relative to the repository root, as in the replaced hook.
      --config=*) a="--config=$root/${a#--config=}"; have_config=true ;;
    esac
    args+=("$a")
  done
  if [ "$create_file" = true ] && [ ! -f "$output_file" ]; then
    # Only a directory that holds Terraform files gets a new file.
    compgen -G './*.tf' > /dev/null || compgen -G './*.tfvars' > /dev/null || compgen -G './*.tofu' > /dev/null || return 0
    mkdir -p "$(dirname "$output_file")"
    printf '# %s\n\n%s\n%s\n' "$(basename "$PWD")" "$begin" "$end" >> "$output_file"
  fi
  [ -f "$output_file" ] || return 0
  if [ "$add_to_existing" != true ] && ! grep -qF "$begin" "$output_file"; then
    return 0
  fi
  local formatter=()
  [ "$have_config" = true ] || formatter=(md)
  terraform-docs --output-mode=inject --output-file="$output_file" "${formatter[@]}" "${args[@]}" ./ > /dev/null
}

status=0
# Sorted unique, one run per directory.
while IFS= read -r dir; do
  [ -n "$dir" ] || continue
  case "$cmd" in
    fmt) terraform fmt "${tool_args[@]}" "$dir" > /dev/null || status=1 ;;
    docs) (cd "$dir" && docs) || status=1 ;;
    tflint)
      # tflint resolves relative config paths and modules from its working directory.
      # Like the replaced hook, install the plugins named in the tflint config before the run.
      (cd "$dir" && tflint --init "${tool_args[@]}" > /dev/null && tflint "${tool_args[@]}") || status=1
      ;;
    *) echo "unknown command: $cmd" >&2; exit 2 ;;
  esac
done < <(printf '%s\n' "${dirs[@]}" | sort -u)

exit "$status"
