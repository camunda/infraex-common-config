# OpenSRE CI triage

The reusable workflow `.github/workflows/opensre-triage-global.yml` collects failed
job logs, sends excerpts to OpenRouter for diagnosis, and posts unverified
AI-generated suggestions to Slack. It no longer provides a composite action.

## Security boundary

| Job | GitHub permissions | Credentials and work |
| --- | --- | --- |
| `collect` | `actions: read` | Reads runs and job logs, restores the signature cache, and uploads selected contexts. |
| `secrets` | `id-token: write` | Uses Vault OIDC to wrap only the OpenRouter key. |
| `investigate` | `{}` | Consumes the single-use wrapping token, then runs OpenSRE with the OpenRouter key. |
| `post` | `actions: read`, `id-token: write` | Reads the artifacts, gets the Slack token from Vault, posts results, and saves the cache. |

OpenSRE runs in a separate job with no Slack token, Vault login, OIDC token, or
GitHub token permissions. The wrapping token is consumed before diagnosis.
The minimal subprocess environment is defense in depth, not an OS sandbox.
GitHub also provides an Actions runtime token for same-run artifacts.
Re-run all jobs after a failure; the wrapping token is single-use.

Log excerpts and metadata are uploaded as an artifact for one day. People with
repository access may be able to download them. Excerpts leave GitHub for
OpenRouter, and the diagnosis can quote evidence in Slack. Logs can contain
sensitive data even in public repositories; review the data-sharing policy
before use. Private repositories require `allow-private: true`.

The Vault role must read the configured OpenRouter and Slack paths. The Slack
bot needs `chat:write` and channel access. Thread replies also need the relevant
history scope, such as `channels:history` for public channels. Without that
scope, the workflow posts a new message.

## Inputs and limits

The reusable workflow accepts `lookback-minutes` (default `60`),
`max-investigations` (`5`), `allow-private` (`false`), `opensre-ref`,
`openrouter-base-url`, `model`, `toolcall-model`, `slack-channel-id`,
`vault-secret-path`, and `vault-slack-secret-path`. See the workflow for their
defaults and optional Vault connection secrets. The caller needs `actions: read`
and `id-token: write`.

The run search uses the creation time and reads at most ten pages. Runs created
before the lookback window are not included, even if they fail within it. A
page limit emits a warning. Posted signatures remain in the Actions cache for
seven days; eviction or separate concurrent callers can cause duplicates.
