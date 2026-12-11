# Import secrets from Vault

## Description

Reads KV secrets from HashiCorp Vault with the GitHub OIDC (JWT) login and exports them as masked
environment variables. It replaces `hashicorp/vault-action` for the subset of inputs SMX workflows use.
The calling job needs the `id-token: write` permission.


## Inputs

| name | description | required | default |
| --- | --- | --- | --- |
| `url` | <p>The address of the Vault instance.</p> | `true` | `""` |
| `role` | <p>The Vault role for GitHub OIDC (JWT) authentication.</p> | `true` | `""` |
| `path` | <p>The Vault auth backend path for GitHub OIDC (JWT) authentication.</p> | `false` | `jwt` |
| `jwt_audience` | <p>The GitHub OIDC audience for Vault (JWT) authentication.</p> | `true` | `""` |
| `secrets` | <p>Secrets to read, separated by <code>;</code> or new lines. Each entry is <code>&lt;kv path&gt; &lt;key&gt;</code> or <code>&lt;kv path&gt; &lt;key&gt; | &lt;ENV_NAME&gt;</code>. KV v2 paths include <code>data/</code>, for example <code>secret/data/team/ci MY_KEY | MY_ENV</code>. Without a name, the variable is the key in upper case, with <code>.</code> replaced by <code>__</code> and <code>-</code> removed.</p> | `true` | `""` |
| `export_env` | <p>Export each secret as an environment variable for the next steps of the job. Set it to <code>false</code> to keep the secrets out of the job environment and read them from the <code>secrets</code> output.</p> | `false` | `true` |


## Outputs

| name | description |
| --- | --- |
| `secrets` | <p>JSON object of the imported secrets by variable name, for example <code>fromJSON(steps.vault.outputs.secrets).MY_ENV</code>.</p> |


## Runs

This action is a `composite` action.

## Usage

```yaml
- uses: camunda/infraex-common-config/.github/actions/vault-secrets@main
  with:
    url:
    # The address of the Vault instance.
    #
    # Required: true
    # Default: ""

    role:
    # The Vault role for GitHub OIDC (JWT) authentication.
    #
    # Required: true
    # Default: ""

    path:
    # The Vault auth backend path for GitHub OIDC (JWT) authentication.
    #
    # Required: false
    # Default: jwt

    jwt_audience:
    # The GitHub OIDC audience for Vault (JWT) authentication.
    #
    # Required: true
    # Default: ""

    secrets:
    # Secrets to read, separated by `;` or new lines. Each entry is `<kv path> <key>` or
    # `<kv path> <key> | <ENV_NAME>`. KV v2 paths include `data/`, for example
    # `secret/data/team/ci MY_KEY | MY_ENV`. Without a name, the variable is the key in upper case, with `.` replaced by `__` and `-` removed.
    #
    # Required: true
    # Default: ""

    export_env:
    # Export each secret as an environment variable for the next steps of the job.
    # Set it to `false` to keep the secrets out of the job environment and read them from the `secrets` output.
    #
    # Required: false
    # Default: true
```
