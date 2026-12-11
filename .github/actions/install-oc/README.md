# Install the OpenShift CLI

## Description

Installs `oc` from the OpenShift mirror (mirror.openshift.com) and checks the archive against the
`sha256sum.txt` of the same release directory. It replaces `redhat-actions/openshift-tools-installer`
for callers that cannot use third-party actions. A version `x.y` follows the stable channel of that
minor release, a version `x.y.z` is an exact release. Linux runners only.


## Inputs

| name | description | required | default |
| --- | --- | --- | --- |
| `version` | <p>OpenShift client version, <code>x.y</code> (stable channel) or <code>x.y.z</code> (exact release).</p> | `true` | `""` |


## Runs

This action is a `composite` action.

## Usage

```yaml
- uses: camunda/infraex-common-config/.github/actions/install-oc@main
  with:
    version:
    # OpenShift client version, `x.y` (stable channel) or `x.y.z` (exact release).
    #
    # Required: true
    # Default: ""
```
