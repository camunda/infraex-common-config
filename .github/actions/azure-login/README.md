# Azure login with OIDC

## Description

Logs the Azure CLI in with the GitHub OIDC token of the job (federated credential). It replaces
`azure/login` for callers that cannot use third-party actions. The calling job needs the
`id-token: write` permission, and the runner needs `az` and `jq`.


## Inputs

| name | description | required | default |
| --- | --- | --- | --- |
| `client-id` | <p>Client ID of the Azure app registration or managed identity.</p> | `true` | `""` |
| `tenant-id` | <p>Azure tenant ID.</p> | `true` | `""` |
| `subscription-id` | <p>Azure subscription ID to select after the login.</p> | `true` | `""` |


## Runs

This action is a `composite` action.

## Usage

```yaml
- uses: camunda/infraex-common-config/.github/actions/azure-login@main
  with:
    client-id:
    # Client ID of the Azure app registration or managed identity.
    #
    # Required: true
    # Default: ""

    tenant-id:
    # Azure tenant ID.
    #
    # Required: true
    # Default: ""

    subscription-id:
    # Azure subscription ID to select after the login.
    #
    # Required: true
    # Default: ""
```
