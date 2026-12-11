#!/usr/bin/env python3
"""Check a commit message against Conventional Commits (commit-msg hook).

Usage: conventional_commit.py [--strict] [--force-scope] [TYPE ...] COMMIT_MSG_FILE
Types are positional, as in compilerla/conventional-pre-commit; the last argument is the message file.
--strict      also refuse merge, fixup! and squash! commits
--force-scope require a scope: type(scope): subject
"""
import argparse
import re
import sys

DEFAULT_TYPES = ["build", "chore", "ci", "docs", "feat", "fix", "perf", "refactor", "revert", "style", "test"]


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--strict", action="store_true")
    parser.add_argument("--force-scope", action="store_true")
    parser.add_argument("args", nargs="+", metavar="[TYPE ...] COMMIT_MSG_FILE")
    args = parser.parse_args()
    args.msg_file = args.args[-1]
    args.types = args.args[:-1] or DEFAULT_TYPES

    with open(args.msg_file, encoding="utf-8") as f:
        lines = [line for line in f.read().splitlines() if not line.startswith("#")]
    subject = next((line for line in lines if line.strip()), "")

    if not args.strict and re.match(r"^(Merge |fixup! |squash! |amend! )", subject):
        return 0

    scope = r"\([^()\s][^()]*\)" if args.force_scope else r"(\([^()\s][^()]*\))?"
    if re.match(rf"^({'|'.join(map(re.escape, args.types))}){scope}!?: \S", subject):
        return 0

    shape = "type(scope): subject" if args.force_scope else "type(scope)?: subject"
    print(f"Commit message does not follow Conventional Commits ({shape}).")
    print(f"Allowed types: {', '.join(args.types)}")
    print(f"Got: {subject!r}")
    return 1


if __name__ == "__main__":
    sys.exit(main())
