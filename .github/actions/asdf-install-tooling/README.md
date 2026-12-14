# Install tools from .tool-versions

## Description

Install the tools pinned in the .tool-versions files, without asdf and without asdf plugins.
Each tool comes from its vendor's own release channel, checked against the vendor's checksum
when one is published (see tooling/README.md). The action:
  - Installs Python with actions/setup-python when a file pins python
  - Restores the tools from the cache when the files and the installer are unchanged
  - Otherwise runs tooling/install-tools.sh, then caches ~/.camunda-tools
  - Puts ~/.camunda-tools/bin, ~/go/bin (go install) and the npm global bin directory on PATH
The action keeps its historical name and inputs so existing callers do not change.


## Inputs

| name | description | required | default |
| --- | --- | --- | --- |
| `version` | <p>Deprecated and ignored. asdf is no longer installed.</p> | `false` | `""` |
| `os` | <p>Target OS (linux or darwin)</p> | `false` | `linux` |
| `arch` | <p>Target architecture (amd64 or arm64). Default will try to detect runner arch.</p> | `false` | `auto` |
| `cache` | <p>Use cache for tools installed</p> | `false` | `true` |
| `tool_versions_files` | <p>Comma-separated list of .tool-versions files</p> | `false` | `.tool-versions` |


## Runs

This action is a `composite` action.

## Usage

```yaml
- uses: camunda/infraex-common-config/.github/actions/asdf-install-tooling@main
  with:
    version:
    # Deprecated and ignored. asdf is no longer installed.
    #
    # Required: false
    # Default: ""

    os:
    # Target OS (linux or darwin)
    #
    # Required: false
    # Default: linux

    arch:
    # Target architecture (amd64 or arm64). Default will try to detect runner arch.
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
