# Install asdf and tools

## Description

Install asdf and all tools listed in the .tool-versions file.
This action will:
  - Check if the tools are present in the cache, otherwise it will:
  - Download and verify the asdf binary
  - Extract and install it in ~/.local/bin
  - Install each plugin listed in .tool-versions at the commit pinned in plugins.lock
  - Install the required tool versions using asdf
  - Cache the installed tools

plugins.lock has one line for each plugin: name, repository, branch and commit. On every run,
also after a full cache hit, the action removes the plugins that no .tool-versions file names
and checks out each named plugin at its pinned commit. A plugin that is not in the file stops
the job. Renovate moves each commit to the head of its branch.


## Inputs

| name | description | required | default |
| --- | --- | --- | --- |
| `version` | <p>asdf version</p> | `false` | `v0.20.2` |
| `os` | <p>Target OS (linux or darwin)</p> | `false` | `linux` |
| `arch` | <p>Target architecture (amd64, arm64, etc.). Default will try to detect runner arch.</p> | `false` | `auto` |
| `cache` | <p>Use cache for tools installed</p> | `false` | `true` |
| `tool_versions_files` | <p>Comma-separated list of .tool-versions files</p> | `false` | `.tool-versions` |


## Runs

This action is a `composite` action.

## Usage

```yaml
- uses: camunda/infraex-common-config/.github/actions/asdf-install-tooling@main
  with:
    version:
    # asdf version
    #
    # Required: false
    # Default: v0.20.2

    os:
    # Target OS (linux or darwin)
    #
    # Required: false
    # Default: linux

    arch:
    # Target architecture (amd64, arm64, etc.). Default will try to detect runner arch.
    #
    # Required: false
    # Default: auto

    cache:
    # Use cache for tools installed
    #
    # Required: false
    # Default: true

    tool_versions_files:
    # Comma-separated list of .tool-versions files
    #
    # Required: false
    # Default: .tool-versions
```
