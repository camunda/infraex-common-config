# Triage failed CI jobs with OpenSRE

## Description

Sends failed job log excerpts to OpenRouter and posts unverified AI suggestions to Slack.
Logs can contain sensitive data even in public repositories; review the data-sharing policy
before enabling this action. Private repositories require `allow-private: true`.

The calling job needs `actions: read`, `contents: read` and `id-token: write`. Vault must
grant the role access to the OpenRouter and Slack secrets. The Slack bot needs `chat:write`
and channel access. Thread replies also need the appropriate history scope, such as
`channels:history` for public channels; without it the action posts a new message.

Successfully posted signatures remain in the Actions cache for seven days. Cache eviction,
branch boundaries or concurrent independent callers can cause duplicates. The reusable
workflow serializes its own runs. This action installs a checksum-pinned Linux x86-64 `uv` wheel.


## Inputs

| name | description | required | default |
| --- | --- | --- | --- |
| `lookback-minutes` | <p>Lookback window for completed failed runs, in minutes.</p> | `false` | `60` |
| `max-investigations` | <p>Maximum OpenSRE calls per run.</p> | `false` | `5` |
| `allow-private` | <p>Allow private repository logs to be sent to a third-party LLM.</p> | `false` | `false` |
| `opensre-ref` | <p>Full commit SHA of OpenSRE.</p> | `false` | `4e5d61fc52ddbd639f314a313142c7fe65415ab9` |
| `openrouter-base-url` | <p>OpenAI-compatible OpenRouter endpoint.</p> | `false` | `https://us.openrouter.ai/api/v1` |
| `model` | <p>OpenRouter model for diagnosis.</p> | `false` | `z-ai/glm-5.3` |
| `toolcall-model` | <p>OpenRouter model for tool calls.</p> | `false` | `deepseek/deepseek-v4.1-flash` |
| `slack-channel-id` | <p>Slack channel containing failure alerts.</p> | `false` | `C076N4G1162` |
| `vault-secret-path` | <p>Vault path containing <code>OPENROUTER_API_KEY</code>.</p> | `false` | `secret/data/products/smx/ci/opensre` |
| `vault-slack-secret-path` | <p>Vault path containing <code>SLACK_BOT_TOKEN</code>.</p> | `false` | `secret/data/products/smx/ci/slack` |
| `vault-url` | <p>Vault server URL.</p> | `false` | `https://vault.int.camunda.com` |
| `vault-jwt-path` | <p>Vault JWT authentication path.</p> | `false` | `github-actions-camunda` |
| `vault-jwt-role` | <p>Vault JWT role.</p> | `false` | `github-actions-smx-ci` |
| `vault-jwt-audience` | <p>Vault JWT audience.</p> | `false` | `camunda-vault` |


## Runs

This action is a `composite` action.

## Usage

```yaml
- uses: camunda/infraex-common-config/.github/actions/opensre-triage@main
  with:
    lookback-minutes:
    # Lookback window for completed failed runs, in minutes.
    #
    # Required: false
    # Default: 60

    max-investigations:
    # Maximum OpenSRE calls per run.
    #
    # Required: false
    # Default: 5

    allow-private:
    # Allow private repository logs to be sent to a third-party LLM.
    #
    # Required: false
    # Default: false

    opensre-ref:
    # Full commit SHA of OpenSRE.
    #
    # Required: false
    # Default: 4e5d61fc52ddbd639f314a313142c7fe65415ab9

    openrouter-base-url:
    # OpenAI-compatible OpenRouter endpoint.
    #
    # Required: false
    # Default: https://us.openrouter.ai/api/v1

    model:
    # OpenRouter model for diagnosis.
    #
    # Required: false
    # Default: z-ai/glm-5.3

    toolcall-model:
    # OpenRouter model for tool calls.
    #
    # Required: false
    # Default: deepseek/deepseek-v4.1-flash

    slack-channel-id:
    # Slack channel containing failure alerts.
    #
    # Required: false
    # Default: C076N4G1162

    vault-secret-path:
    # Vault path containing `OPENROUTER_API_KEY`.
    #
    # Required: false
    # Default: secret/data/products/smx/ci/opensre

    vault-slack-secret-path:
    # Vault path containing `SLACK_BOT_TOKEN`.
    #
    # Required: false
    # Default: secret/data/products/smx/ci/slack

    vault-url:
    # Vault server URL.
    #
    # Required: false
    # Default: https://vault.int.camunda.com

    vault-jwt-path:
    # Vault JWT authentication path.
    #
    # Required: false
    # Default: github-actions-camunda

    vault-jwt-role:
    # Vault JWT role.
    #
    # Required: false
    # Default: github-actions-smx-ci

    vault-jwt-audience:
    # Vault JWT audience.
    #
    # Required: false
    # Default: camunda-vault
```
