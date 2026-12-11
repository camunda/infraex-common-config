# Tool installer

`install-tools.sh` installs the tools that a repository pins in `.tool-versions`. It does not use asdf or asdf plugins. Each tool has a definition in `tools/<tool>.sh` that names the vendor's own release URL, the vendor's checksum file and the binaries to link. The same script runs on a laptop and in CI.

Versions stay in each repository's `.tool-versions`. Renovate updates them there, as before.

## Use it

Locally, from a repository that has a `.tool-versions` file:

```bash
tooling/install-tools.sh                  # install every tool in ./.tool-versions
tooling/install-tools.sh -t helm -t jq    # install only these tools
tooling/install-tools.sh --list           # list the tools that have a definition
export PATH="$HOME/.camunda-tools/bin:$PATH"
```

A repository that does not contain this script gets it at a pinned commit. This `just` recipe is the pattern:

```just
# renovate: datasource=git-refs depName=https://github.com/camunda/infraex-common-config
installer_sha := "<commit sha>"

install-tooling:
    #!/usr/bin/env bash
    set -euo pipefail
    dir="${CAMUNDA_TOOLS_DIR:-$HOME/.camunda-tools}/installer-{{ installer_sha }}"
    if [ ! -x "$dir/tooling/install-tools.sh" ]; then
      rm -rf "$dir"
      mkdir -p "$dir"
      curl -fsSL "https://github.com/camunda/infraex-common-config/archive/{{ installer_sha }}.tar.gz" | tar -xz --strip-components=1 -C "$dir"
    fi
    "$dir/tooling/install-tools.sh"
```

In GitHub Actions, use the composite action `.github/actions/asdf-install-tooling`. It keeps its old name and inputs. It installs Python with `actions/setup-python`, runs this script, caches `~/.camunda-tools` and adds `~/.camunda-tools/bin` to `PATH`. The action ignores the `version` input.

## Where tools go

| Path | Content |
| --- | --- |
| `$CAMUNDA_TOOLS_DIR/installs/<tool>/<version>-<os>-<arch>/` | One directory for each installed version, with a `.complete` marker |
| `$CAMUNDA_TOOLS_DIR/bin/` | Links to the binaries. When several `.tool-versions` files pin one tool, the first file wins |

`CAMUNDA_TOOLS_DIR` defaults to `~/.camunda-tools`. The first version on a `.tool-versions` line is the active one. The script skips `system` and `path:` pins.

## Checks on a download

The script compares the download with the vendor's checksum (SHA-256 or SHA-512) and stops on a mismatch. When a vendor publishes no checksum, the script prints a warning and trusts TLS to the vendor. Set `CAMUNDA_TOOLS_REQUIRE_CHECKSUM=1` to refuse these tools.

The script installs tools from a package registry (`pip` or `npm`) in their own virtual environment or prefix, at the pinned version. The registry checks the package integrity. These installs have no lock file.

## Tools

| Tool | Source | Checksum | Note |
| --- | --- | --- | --- |
| actionlint, eksctl, golangci-lint, goreleaser, grpcurl, just, kustomize, oras, task, terraform-docs, tflint, tfsec, jq, yq, hadolint, ruff, helm-ct, oc, ripgrep, git-cliff, nodejs, terraform, vault, kind, kubectl, helm, golang | Vendor release page | Vendor checksum file | |
| delta, mkcert, shellcheck, zizmor, direnv, helm-cr | Vendor release page | None published | TLS only |
| awscli | `awscli.amazonaws.com` zip | None (AWS signs with GPG) | Linux only. On macOS install the vendor `.pkg` |
| bats | Source archive of `bats-core` | None published | TLS only |
| pre-commit, yamllint, black, codespell, azure-cli | PyPI | Package integrity by pip | Needs `python3` on `PATH` |
| camunda-yamlfmt | PyPI (`ruamel.yaml`) and `tooling/yamlfmt.py` | Package integrity by pip | Installs the `yamlfmt` command. The version is the `ruamel.yaml` version. The name differs from `yamlfmt` so that Renovate does not read it as google/yamlfmt |
| pnpm, yarn, markdownlint-cli, renovate | npm registry | Package integrity by npm | Needs `npm` on `PATH`, so pin `nodejs` first |
| crev | `camunda/crev` at tag `v<version>` | Git tag | Runs the `bin/install` of the repository, needs `go` and `git` |
| python | Not installed here | | CI uses `actions/setup-python`. Locally, use your package manager and match the minor version |

## Add or change a tool

1. Add `tools/<tool>.sh`. Set `URL`, `SUM`, `FORMAT` (`raw`, `tar`, `zip`, `pip`, `npm` or `custom`) and `BINS`. The variables `VERSION`, `OS` (`linux`, `darwin`), `ARCH` (`amd64`, `arm64`) and `MACHINE` (`x86_64`, `aarch64`, `arm64`) are available.
2. `SUM` is `list:<url>` (a file of `<hash>  <name>` lines), `listcol:<n>:<url>` (hash in column n), `sidecar:<url>` (a file with one hash) or `none:<reason>`.
3. `BINS` lists the files to link, as paths inside the archive. Use `name:linkname` to rename a link.
4. Run `tooling/test.sh` (offline) and `tooling/test.sh --urls` (checks every URL on this platform).
5. Add an annotation above the pin in `.tool-versions` when Renovate cannot find the tool itself, for example `# renovate: datasource=github-releases depName=owner/repo`.

## Pre-commit hooks

The hooks in `.pre-commit-hooks.yaml` run tools that are already on `PATH`, or the scripts in `pre_commit_hooks/`. They do not download anything. Pin the tool in `.tool-versions` and install it with this script.

| Hook id | Tool to pin | Replaces |
| --- | --- | --- |
| `trailing-whitespace`, `end-of-file-fixer`, `check-added-large-files`, `check-json`, `check-toml`, `check-symlinks`, `check-shebang-scripts-are-executable`, `detect-private-key` | `python` | `pre-commit/pre-commit-hooks` |
| `check-yaml` | `python`, `yq` | `pre-commit/pre-commit-hooks` |
| `conventional-pre-commit` | `python` | `compilerla/conventional-pre-commit` |
| `actionlint` | `actionlint`, `shellcheck` | `rhysd/actionlint` (`actionlint`, `actionlint-docker`) |
| `zizmor` | `zizmor` | `zizmorcore/zizmor-pre-commit` |
| `renovate-config-validator` | `nodejs`, `renovate` | `renovatebot/pre-commit-hooks` |
| `shellcheck` | `shellcheck` | `shellcheck-py/shellcheck-py`, `koalaman/shellcheck-precommit` |
| `yamllint` | `python`, `yamllint` | `adrienverge/yamllint` |
| `yamlfmt` | `python`, `camunda-yamlfmt` | `jumanjihouse/pre-commit-hook-yamlfmt` |
| `hadolint` | `hadolint` | `hadolint/hadolint` |
| `markdownlint`, `markdownlint-fix` | `nodejs`, `markdownlint-cli` | `igorshubovych/markdownlint-cli` |
| `codespell` | `python`, `codespell` | `codespell-project/codespell` |
| `black` | `python`, `black` | `psf/black` |
| `terraform_fmt` | `terraform` | `antonbabenko/pre-commit-terraform` |
| `terraform_tflint` | `tflint` | `antonbabenko/pre-commit-terraform` |
| `terraform_docs` | `terraform-docs` | `antonbabenko/pre-commit-terraform` |
| `go-fmt`, `go-mod-tidy` | `golang` | `tekwizely/pre-commit-golang` |

Differences from the replaced hooks:

- `check-yaml` uses `yq` for the syntax check, so it accepts what `yq` accepts. `check-json` and `check-toml` use the Python standard library (`tomllib` needs Python 3.11 or later).
- `check-added-large-files` checks only the files staged as added, unless you pass `--enforce-all`. This matches the upstream default.
- `terraform_fmt`, `terraform_tflint` and `terraform_docs` accept `--args=<flag>` and expand `__GIT_WORKING_DIR__`. They run once for each directory with a changed file. There is no `terraform_validate`.
- `yamlfmt` is the one hook that still runs a third-party library: `ruamel.yaml`, the library the replaced hook used, pinned in `.tool-versions` as `camunda-yamlfmt <ruamel.yaml version>`. Its layout is the same as the replaced hook (4-space mappings, `---` start).
- `renovate-config-validator` needs `renovate` from npm, which is large. It is the same package that the replaced hook installed.
