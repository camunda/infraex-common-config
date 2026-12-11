# Matrix outputs - write

## Description

Saves the outputs of one matrix job as an artifact, so that a later job can merge the outputs of all
matrix jobs with `camunda/infra-global-github-actions/matrix-outputs-read` (same `matrix-step-name`).
It replaces `cloudposse/github-action-matrix-outputs-write` for callers that cannot use third-party
actions, and writes the same file format.


## Inputs

| name | description | required | default |
| --- | --- | --- | --- |
| `matrix-step-name` | <p>Name of the output group. The reading job uses the same name. Only <code>[A-Za-z0-9._-]</code> is allowed.</p> | `true` | `""` |
| `matrix-key` | <p>Key of this matrix job in the merged result, for example <code>${{ matrix.distro.name }}</code>.</p> | `true` | `""` |
| `outputs` | <p>One <code>name: value</code> per line. A value ends at the end of its line. Pass values as expressions, for example <code>kubeconfig: ${{ steps.export.outputs.file }}</code>.</p> | `true` | `""` |


## Outputs

| name | description |
| --- | --- |
| `artifact-name` | <p>Name of the uploaded artifact.</p> |


## Runs

This action is a `composite` action.

## Usage

```yaml
- uses: camunda/infraex-common-config/.github/actions/matrix-outputs-write@main
  with:
    matrix-step-name:
    # Name of the output group. The reading job uses the same name. Only `[A-Za-z0-9._-]` is allowed.
    #
    # Required: true
    # Default: ""

    matrix-key:
    # Key of this matrix job in the merged result, for example `${{ matrix.distro.name }}`.
    #
    # Required: true
    # Default: ""

    outputs:
    # One `name: value` per line. A value ends at the end of its line. Pass values as expressions,
    # for example `kubeconfig: ${{ steps.export.outputs.file }}`.
    #
    # Required: true
    # Default: ""
```
