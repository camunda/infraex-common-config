#!/usr/bin/env python3
"""File hygiene checks for pre-commit, standard library only (plus `yq` for YAML).

Usage: file_checks.py CHECK [--option ...] FILE...
"""
import argparse
import json
import os
import subprocess
import sys
import tomllib

PRIVATE_KEY_MARKERS = [
    b"BEGIN RSA PRIVATE KEY",
    b"BEGIN DSA PRIVATE KEY",
    b"BEGIN EC PRIVATE KEY",
    b"BEGIN OPENSSH PRIVATE KEY",
    b"BEGIN PRIVATE KEY",
    b"PuTTY-User-Key-File-2",
    b"BEGIN SSH2 ENCRYPTED PRIVATE KEY",
    b"BEGIN PGP PRIVATE KEY BLOCK",
    b"BEGIN ENCRYPTED PRIVATE KEY",
    b"BEGIN OpenVPN Static key V1",
]


def trailing_whitespace(files, _args):
    failed = False
    for name in files:
        with open(name, "rb") as f:
            data = f.read()
        lines = data.splitlines(keepends=True)
        out = []
        for line in lines:
            body = line.rstrip(b"\r\n")
            out.append(body.rstrip(b" \t\f\v") + line[len(body):])
        new = b"".join(out)
        if new != data:
            with open(name, "wb") as f:
                f.write(new)
            print(f"Fixing {name}")
            failed = True
    return failed


def end_of_file_fixer(files, _args):
    failed = False
    for name in files:
        with open(name, "rb") as f:
            data = f.read()
        if not data:
            continue
        stripped = data.rstrip(b"\r\n")
        eol = b"\r\n" if data.endswith(b"\r\n") else b"\n"
        new = stripped + eol if stripped else b""
        if new != data:
            with open(name, "wb") as f:
                f.write(new)
            print(f"Fixing {name}")
            failed = True
    return failed


def staged_additions():
    out = subprocess.run(
        ["git", "diff", "--cached", "--name-only", "--diff-filter=A", "-z"],
        capture_output=True, check=True,
    ).stdout
    return {n.decode() for n in out.split(b"\0") if n}


def check_added_large_files(files, args):
    # Like the upstream hook, only newly added files count unless --enforce-all is given.
    limit = args.maxkb * 1024
    added = None if args.enforce_all else staged_additions()
    failed = False
    for name in files:
        if added is not None and name not in added:
            continue
        if os.path.getsize(name) > limit:
            print(f"{name} ({os.path.getsize(name) // 1024} KB) exceeds {args.maxkb} KB.")
            failed = True
    return failed


def check_yaml(files, args):
    failed = False
    for name in files:
        # yq reads every document of a multi-document file; a parse error exits non-zero.
        cmd = ["yq", "eval", "true", name]
        if not args.allow_multiple_documents:
            with open(name, "rb") as f:
                docs = [d for d in f.read().split(b"\n---") if d.strip()]
            if len(docs) > 1:
                print(f"{name}: multiple documents (use --allow-multiple-documents)")
                failed = True
                continue
        r = subprocess.run(cmd, capture_output=True, text=True)
        if r.returncode:
            print(f"{name}: {r.stderr.strip()}")
            failed = True
    return failed


def parse_check(loader):
    def run(files, _args):
        failed = False
        for name in files:
            try:
                with open(name, "rb") as f:
                    loader(f.read())
            except (ValueError, tomllib.TOMLDecodeError) as e:
                print(f"{name}: {e}")
                failed = True
        return failed
    return run


def check_symlinks(files, _args):
    failed = False
    for name in files:
        if os.path.islink(name) and not os.path.exists(name):
            print(f"{name}: broken symlink")
            failed = True
    return failed


def check_shebang_scripts_are_executable(files, _args):
    failed = False
    for name in files:
        if os.path.islink(name):
            continue
        with open(name, "rb") as f:
            if f.read(2) != b"#!":
                continue
        # The git index is the truth on checkouts that ignore file modes.
        mode = subprocess.run(
            ["git", "ls-files", "-s", "--", name], capture_output=True, text=True
        ).stdout.split(" ")[0]
        executable = mode == "100755" if mode else os.access(name, os.X_OK)
        if not executable:
            print(f"{name}: has a shebang but is not executable. Run: chmod +x {name}")
            failed = True
    return failed


def detect_private_key(files, _args):
    failed = False
    for name in files:
        with open(name, "rb") as f:
            data = f.read()
        if any(m in data for m in PRIVATE_KEY_MARKERS):
            print(f"{name}: private key detected")
            failed = True
    return failed


CHECKS = {
    "trailing-whitespace": trailing_whitespace,
    "end-of-file-fixer": end_of_file_fixer,
    "check-added-large-files": check_added_large_files,
    "check-yaml": check_yaml,
    "check-json": parse_check(json.loads),
    "check-toml": parse_check(lambda b: tomllib.loads(b.decode())),
    "check-symlinks": check_symlinks,
    "check-shebang-scripts-are-executable": check_shebang_scripts_are_executable,
    "detect-private-key": detect_private_key,
}


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("check", choices=sorted(CHECKS))
    parser.add_argument("--maxkb", type=int, default=500)
    parser.add_argument("--enforce-all", action="store_true")
    parser.add_argument("--allow-multiple-documents", "-m", action="store_true")
    parser.add_argument("files", nargs="*")
    args = parser.parse_args()
    return 1 if CHECKS[args.check](args.files, args) else 0


if __name__ == "__main__":
    sys.exit(main())
