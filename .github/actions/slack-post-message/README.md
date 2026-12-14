# Post a Slack message

## Description

Posts a payload with the Slack Web API method `chat.postMessage` and fails when Slack answers
`ok: false`. It replaces `slackapi/slack-github-action` for callers that cannot use third-party
actions. To alert on a workflow failure, use `report-failure-on-slack`, which also handles silencing.


## Inputs

| name | description | required | default |
| --- | --- | --- | --- |
| `token` | <p>Slack bot token.</p> | `true` | `""` |
| `payload` | <p>JSON payload of <code>chat.postMessage</code> (<code>channel</code>, <code>text</code>, <code>blocks</code>, …).</p> | `true` | `""` |


## Outputs

| name | description |
| --- | --- |
| `ts` | <p>Timestamp of the posted message.</p> |
| `channel-id` | <p>ID of the channel the message went to.</p> |


## Runs

This action is a `composite` action.

## Usage

```yaml
- uses: camunda/infraex-common-config/.github/actions/slack-post-message@main
  with:
    token:
    # Slack bot token.
    #
    # Required: true
    # Default: ""

    payload:
    # JSON payload of `chat.postMessage` (`channel`, `text`, `blocks`, ...).
    #
    # Required: true
    # Default: ""
```
