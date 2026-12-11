#!/usr/bin/env python3
"""Format YAML files in place: 4-space mappings, dashes offset by 4 with 6-space content, `---` start.

Same layout as jumanjihouse/pre-commit-hook-yamlfmt's defaults, so files already formatted by that
hook do not change. Needs ruamel.yaml (installed by tooling/tools/yamlfmt.sh).
"""
import os
import sys

from ruamel.yaml import YAML


def main():
    yaml = YAML()
    yaml.indent(mapping=4, sequence=6, offset=4)
    yaml.explicit_start = True
    yaml.width = 150
    for name in sys.argv[1:]:
        if os.path.islink(name):
            continue
        with open(name, encoding="utf-8") as f:
            docs = list(yaml.load_all(f))
        with open(name, "w", encoding="utf-8") as f:
            yaml.dump_all(docs, f)


if __name__ == "__main__":
    main()
