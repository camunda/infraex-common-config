#!/usr/bin/env bash
# Install the tools pinned in .tool-versions from their vendors' own release channels.
# No asdf, no asdf plugin: each tool has a small definition in tooling/tools/<tool>.sh
# (see tooling/README.md). Works the same on a laptop and in CI.
#
#   install-tools.sh [-f FILE]... [-t TOOL]... [--check-urls] [--list]
#
#   -f FILE       .tool-versions file to read (repeatable, default ./.tool-versions)
#   -t TOOL       install only this tool (repeatable)
#   --check-urls  do not install: check that every asset and checksum URL answers
#   --list        print the tools this installer knows
#
# Environment:
#   CAMUNDA_TOOLS_DIR   install root (default ~/.camunda-tools); binaries are linked in $CAMUNDA_TOOLS_DIR/bin
#   CAMUNDA_TOOLS_REQUIRE_CHECKSUM=1  refuse tools whose vendor publishes no checksum
#   CAMUNDA_TOOLS_SKIP  space-separated tools to leave alone (CI installs python with actions/setup-python)
#   CAMUNDA_TOOLS_OS / CAMUNDA_TOOLS_ARCH  override the detected platform (linux|darwin, amd64|arm64)
set -euo pipefail

HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
DEFS="${CAMUNDA_TOOLS_DEFS:-$HERE/tools}" # tests point this at fixtures
ROOT="${CAMUNDA_TOOLS_DIR:-$HOME/.camunda-tools}"
BIN="$ROOT/bin"

files=()
only=()
mode=install
while [ $# -gt 0 ]; do
  case "$1" in
    -f) files+=("${2:?-f needs a file}"); shift 2 ;;
    -t) only+=("${2:?-t needs a tool}"); shift 2 ;;
    --check-urls) mode=check; shift ;;
    --list) mode=list; shift ;;
    -h | --help) sed -n '2,/^set -/p' "$0" | sed '$d; s/^# \{0,1\}//'; exit 0 ;;
    *) echo "unknown argument: $1" >&2; exit 2 ;;
  esac
done
[ "${#files[@]}" -gt 0 ] || files=(.tool-versions)

if [ "$mode" = list ]; then
  for f in "$DEFS"/*.sh; do basename "$f" .sh; done
  exit 0
fi

OS="${CAMUNDA_TOOLS_OS:-$(uname -s | tr '[:upper:]' '[:lower:]')}"
case "$OS" in linux | darwin) ;; *) echo "unsupported OS: $OS" >&2; exit 1 ;; esac
ARCH="${CAMUNDA_TOOLS_ARCH:-$(uname -m)}"
# shellcheck disable=SC2034 # MACHINE is read by the tool definitions
case "$ARCH" in
  x86_64 | amd64) ARCH=amd64 MACHINE=x86_64 ;;
  aarch64 | arm64) ARCH=arm64; [ "$OS" = darwin ] && MACHINE=arm64 || MACHINE=aarch64 ;;
  *) echo "unsupported architecture: $ARCH" >&2; exit 1 ;;
esac

say() { printf '==> %s\n' "$*"; }
fail() { printf '::error::%s\n' "$*" >&2; exit 1; }
# Hash $1 with the algorithm that matches the length of the expected digest $2 (sha256 or sha512).
digest() { shasum -a $(( ${#2} == 128 ? 512 : 256 )) "$1" | awk '{print $1}'; }
fetch() { curl --fail --silent --show-error --location --retry 3 --retry-delay 2 --connect-timeout 20 --max-time 900 -o "$2" "$1"; }

# Load tools/<tool>.sh in a clean state. Definitions set: URL, FORMAT, BINS and SUM (see README).
load() {
  URL='' FORMAT='' BINS='' SUM='' PKG='' UNMANAGED='' ASSET=''
  [ -f "$DEFS/$1.sh" ] || fail "No installer definition for '$1'. Add tooling/tools/$1.sh."
  # shellcheck disable=SC2034 # read by the tool definitions
  VERSION="$2"
  # shellcheck source=/dev/null
  . "$DEFS/$1.sh"
  [ -n "$ASSET" ] || ASSET="${URL##*/}"
}

# Print the expected digest of $ASSET, or nothing when the vendor publishes none.
expected_sum() {
  local out
  out="$(raw_sum)"
  case "$out" in '' | *[!0-9a-f]*) [ -z "$out" ] || fail "$ASSET: the checksum source did not return a hex digest (got '${out:0:40}')" ;; esac
  printf '%s' "$out"
}

raw_sum() {
  local kind="${SUM%%:*}" ref="${SUM#*:}" tmp col
  case "$kind" in
    none) return 0 ;;
    sidecar | list | listcol)
      col=1
      if [ "$kind" = listcol ]; then col="${ref%%:*}"; ref="${ref#*:}"; fi
      tmp="$(mktemp)"
      fetch "$ref" "$tmp"
      if [ "$kind" = sidecar ]; then
        awk 'NR == 1 {print $1}' "$tmp"
      elif [ "$kind" = listcol ]; then
        awk -v n="$ASSET" -v c="$col" '$1 == n {print $c; exit}' "$tmp"
      else
        awk -v n="$ASSET" '{f = $NF; sub(/^\*/, "", f); sub(/^\.\//, "", f); if (f == n) {print $1; exit}}' "$tmp"
      fi
      rm -f "$tmp"
      ;;
    *) fail "bad SUM '$SUM' in tool definition" ;;
  esac
}

link_bins() { # tool dir
  local entry src name
  mkdir -p "$BIN"
  for entry in $BINS; do
    name="${entry##*/}"
    src="$(find "$2" \( -type f -o -type l \) -path "*/${entry}" | head -n 1)"
    [ -n "$src" ] || fail "$1: binary '$entry' not found in $2"
    chmod +x "$src" 2> /dev/null || true
    # When several files pin different versions of a tool, the first file on the command line wins.
    case " ${LINKED[*]:-} " in *" $name "*) continue ;; esac
    ln -sfn "$src" "$BIN/$name"
    LINKED+=("$name")
  done
}

install_one() { # tool version
  local tool="$1" version="$2" dir tmp sum actual
  case " ${CAMUNDA_TOOLS_SKIP:-} " in *" $tool "*) say "$tool: skipped (CAMUNDA_TOOLS_SKIP)"; return 0 ;; esac
  load "$tool" "$version"
  if [ -n "$UNMANAGED" ]; then
    say "$tool $version: not installed by this script: $UNMANAGED"
    return 0
  fi
  dir="$ROOT/installs/$tool/$version-$OS-$ARCH"
  if [ ! -f "$dir/.complete" ]; then
    say "$tool $version: installing"
    rm -rf "$dir"
    mkdir -p "$dir"
    tmp="$(mktemp -d)"
    case "$FORMAT" in
      pip)
        command -v python3 > /dev/null || fail "$tool needs python3 on PATH"
        python3 -m venv "$dir/venv"
        "$dir/venv/bin/pip" install --quiet --disable-pip-version-check "$PKG==$version"
        BINS_ROOT="$dir/venv/bin"
        ;;
      npm)
        command -v npm > /dev/null || fail "$tool needs npm on PATH (install nodejs first)"
        npm install --silent --no-audit --no-fund --prefix "$dir" "$PKG@$version"
        BINS_ROOT="$dir/node_modules/.bin"
        ;;
      custom)
        install_custom "$dir" # defined by the tool file
        BINS_ROOT="$dir"
        ;;
      raw | tar | zip)
        fetch "$URL" "$tmp/$ASSET"
        sum="$(expected_sum)"
        if [ -n "$sum" ]; then
          actual="$(digest "$tmp/$ASSET" "$sum")"
          [ "$actual" = "$sum" ] || fail "$tool $version: checksum mismatch for $ASSET (expected $sum, got $actual)"
        elif [ "${CAMUNDA_TOOLS_REQUIRE_CHECKSUM:-0}" = 1 ]; then
          fail "$tool $version: the vendor publishes no checksum (${SUM#none:}) and CAMUNDA_TOOLS_REQUIRE_CHECKSUM=1"
        else
          echo "::warning::$tool $version: no checksum to verify (${SUM#none:}); trusting TLS to the vendor."
        fi
        case "$FORMAT" in
          raw) cp "$tmp/$ASSET" "$dir/${BINS%% *}" ;;
          tar) tar -xf "$tmp/$ASSET" -C "$dir" ;;
          zip) unzip -q "$tmp/$ASSET" -d "$dir" ;;
        esac
        BINS_ROOT="$dir"
        ;;
      *) fail "bad FORMAT '$FORMAT' in tools/$tool.sh" ;;
    esac
    rm -rf "$tmp"
    touch "$dir/.complete"
  else
    BINS_ROOT="$dir"
  fi
  link_bins "$tool" "$BINS_ROOT"
}

check_one() { # tool version
  local ref
  load "$1" "$2"
  [ -z "$UNMANAGED" ] || { say "$1 $2: unmanaged"; return 0; }
  [ -z "$URL" ] || curl --fail --silent --location --head --connect-timeout 20 --max-time 60 -o /dev/null "$URL" || fail "$1 $2: asset not reachable: $URL"
  case "$SUM" in
    sidecar:* | list:*) ref="${SUM#*:}" ;;
    listcol:*) ref="${SUM#*:}"; ref="${ref#*:}" ;;
    *) ref='' ;;
  esac
  [ -z "$ref" ] || [ -n "$(expected_sum)" ] || fail "$1 $2: no checksum for $ASSET in $ref"
  say "$1 $2: ok ($OS/$ARCH)"
}

LINKED=()
bad=0
for file in "${files[@]}"; do
  [ -f "$file" ] || fail "$file not found"
  while read -r tool versions; do
    versions="${versions%%#*}"
    case "$tool" in '' | '#'*) continue ;; esac
    if [ "${#only[@]}" -gt 0 ]; then case " ${only[*]} " in *" $tool "*) ;; *) continue ;; esac; fi
    for version in $versions; do
      case "$version" in system | path:* | ref:*) continue ;; esac
      if [ "$mode" = check ]; then (check_one "$tool" "$version") || bad=1; else install_one "$tool" "$version"; fi
      break # only the first version of a line is the active one
    done
  done < "$file"
done

[ "$mode" = check ] && exit "$bad"
say "done. Add $BIN to PATH."
