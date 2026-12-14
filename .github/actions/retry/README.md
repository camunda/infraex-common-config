# Retry a command

## Description

Runs a bash command until it succeeds, with a timeout for each attempt and a wait between attempts.
It replaces `nick-fields/retry` for callers that cannot use third-party actions. The command runs
with the environment of the calling step. Pass values through `env:` and read them as shell
variables, so that the script holds no template expression.


## Inputs

| name | description | required | default |
| --- | --- | --- | --- |
| `command` | <p>Bash script to run.</p> | `true` | `""` |
| `max-attempts` | <p>Number of attempts.</p> | `false` | `3` |
| `timeout-minutes` | <p>Time limit of one attempt, in minutes.</p> | `false` | `10` |
| `retry-wait-seconds` | <p>Pause between two attempts, in seconds.</p> | `false` | `10` |


## Runs

This action is a `composite` action.

## Usage

```yaml
- uses: camunda/infraex-common-config/.github/actions/retry@main
  with:
    command:
    # Bash script to run.
    #
    # Required: true
    # Default: ""

    max-attempts:
    # Number of attempts.
    #
    # Required: false
    # Default: 3

    timeout-minutes:
    # Time limit of one attempt, in minutes.
    #
    # Required: false
    # Default: 10

    retry-wait-seconds:
    # Pause between two attempts, in seconds.
    #
    # Required: false
    # Default: 10
```
