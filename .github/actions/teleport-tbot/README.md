# Teleport kubernetes access with tbot

## Description

Installs the Teleport binaries (checked against the SHA-256 file that Teleport publishes next to the
archive), joins the Teleport cluster with the GitHub OIDC token of the job (`tbot`, one-shot), writes a
kubeconfig and exports `KUBECONFIG`. It replaces `teleport-actions/setup` and `teleport-actions/auth-k8s`
for callers that cannot use third-party actions. The calling job needs `id-token: write`.
Keep the Teleport version in the caller with a Renovate annotation, for example
`# renovate: datasource=custom.teleport-camunda depName=teleport`.


## Inputs

| name | description | required | default |
| --- | --- | --- | --- |
| `version` | <p>Teleport version without the leading <code>v</code>, for example <code>18.11.6</code>.</p> | `true` | `""` |
| `proxy` | <p>Address of the Teleport proxy, for example <code>example.teleport.sh:443</code>.</p> | `true` | `""` |
| `token` | <p>Name of the Teleport join token (GitHub join method).</p> | `true` | `""` |
| `kubernetes-cluster` | <p>Name of the Kubernetes cluster in Teleport.</p> | `true` | `""` |
| `certificate-ttl` | <p>Lifetime of the generated credentials. Match it to the job duration.</p> | `false` | `1h` |


## Outputs

| name | description |
| --- | --- |
| `kubeconfig` | <p>Path of the generated kubeconfig file.</p> |


## Runs

This action is a `composite` action.

## Usage

```yaml
- uses: camunda/infraex-common-config/.github/actions/teleport-tbot@main
  with:
    version:
    # Teleport version without the leading `v`, for example `18.11.6`.
    #
    # Required: true
    # Default: ""

    proxy:
    # Address of the Teleport proxy, for example `example.teleport.sh:443`.
    #
    # Required: true
    # Default: ""

    token:
    # Name of the Teleport join token (GitHub join method).
    #
    # Required: true
    # Default: ""

    kubernetes-cluster:
    # Name of the Kubernetes cluster in Teleport.
    #
    # Required: true
    # Default: ""

    certificate-ttl:
    # Lifetime of the generated credentials. Match it to the job duration.
    #
    # Required: false
    # Default: 1h
```
