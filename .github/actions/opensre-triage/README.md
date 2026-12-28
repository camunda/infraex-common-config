# OpenSRE CI triage

The reusable workflow `.github/workflows/opensre-triage-global.yml` collects failed
job logs, sends excerpts to OpenRouter for diagnosis, and posts unverified
AI-generated suggestions to Slack. Review [Data sharing](#data-sharing) before
use. It no longer provides a composite action.

## Data sharing

For each selected failed job, the workflow sends a bounded excerpt from the job
log to OpenRouter: up to 300 lines before the first `##[error]` marker and error
lines. It also sends repository, workflow, branch, run number, job, and first
failed step metadata. The excerpt comes from the job log; it is not limited to
the failed step. Logs can contain sensitive data, even in public repositories.
This includes logs from pull request runs on the repository's own branches. The
workflow skips pull request runs from forks or with missing repository details.

The default endpoint is the US host `https://us.openrouter.ai/api/v1`. The
default diagnosis model is `z-ai/glm-5.3`, and the default tool-call model is
`deepseek/deepseek-v4.1-flash`. The endpoint and models are configurable. Check
[OpenRouter's privacy policy](https://openrouter.ai/privacy) for data retention.
Diagnoses are sent to Slack and can quote log evidence. To opt out, do not call
the workflow. Private repositories are refused unless `allow-private: true`.

The workflow separately retains the collection and diagnosis artifacts in
GitHub Actions for one day. People with repository access may be able to download
them.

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

The Vault role must read the configured OpenRouter and Slack paths. The Slack
bot needs `chat:write` and channel access. Thread replies also need the relevant
history scope, such as `channels:history` for public channels. Without that
scope, the workflow posts a new message.

## Inputs and limits

The reusable workflow accepts `lookback-minutes` (default `60`),
`max-investigations` (`5`), `allow-private` (`false`), `opensre-ref`,
`openrouter-base-url`, `model`, `toolcall-model`, `slack-channel-id`,
`vault-secret-path`, and `vault-slack-secret-path`. See the workflow for their
defaults and optional Vault connection secrets. The caller needs `actions: read`,
`contents: read`, and `id-token: write`.

The workflow selects failed runs only when a job has a successful step whose name
starts with `Notify in Slack`. It skips `*_target` events and runs without that
step. A successful step does not guarantee delivery: the alert action can silence
notifications, and another step can use the same name.
For jobs that contain the alert, the workflow infers notification jobs from the
job name and the order of failed steps. It can misclassify jobs with other names
or jobs that fail only after an alert.

The run search uses the creation time and reads at most ten pages. Runs created
before the lookback window are not included, even if they fail within it. A
page limit emits a warning. Posted signatures remain in the Actions cache for
seven days; eviction or separate concurrent callers can cause duplicates.
