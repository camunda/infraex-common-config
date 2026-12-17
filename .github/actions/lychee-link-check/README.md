# Check links with lychee

## Description

Runs lychee from a pinned container image and, when links are broken, can open or update a GitHub
issue with the report. It replaces `lycheeverse/lychee-action` and `peter-evans/create-issue-from-file`
for callers that cannot use third-party actions. The runner needs Docker. To report in an issue, the
calling job needs `issues: write`. The step fails when a link is broken, after the issue is written.


## Inputs

| name | description | required | default |
| --- | --- | --- | --- |
| `config` | <p>Path of the lychee configuration file.</p> | `false` | `lychee-links.toml` |
| `paths` | <p>Paths and globs to check, one for each line, unquoted. Empty checks <code>.</code>, <code>*.md</code> and <code>./**/*.md</code>.</p> | `false` | `""` |
| `cache` | <p>Keep the lychee cache in <code>.lycheecache</code> (restore it with <code>actions/cache</code>).</p> | `false` | `false` |
| `token` | <p>GitHub token for lychee, against the rate limit of github.com links. The issue report falls back to the job token.</p> | `false` | `""` |
| `report-issue` | <p>Write the report to an issue when links are broken (<code>true</code> or <code>false</code>).</p> | `false` | `false` |
| `issue-number` | <p>Issue to update with the report. Empty opens a new issue.</p> | `false` | `""` |
| `issue-title` | <p>Title of the issue.</p> | `false` | `Link Checker Report` |
| `issue-labels` | <p>Labels of the issue, separated by commas.</p> | `false` | `report,automated issue` |
| `issue-mention` | <p>Team or user mentioned in the issue body to notify them. GitHub cannot assign an issue to a team. Empty adds no mention.</p> | `false` | `@camunda/smx-medic` |
| `image` | <p>lychee container image, pinned by tag and digest.</p> | `false` | `lycheeverse/lychee:0.24.2@sha256:e2d19e57cf6ab037026f20b8e449a1f30d9d7f81eef4194763aab2eab20bd28d` |


## Runs

This action is a `composite` action.

## Usage

```yaml
- uses: camunda/infraex-common-config/.github/actions/lychee-link-check@main
  with:
    config:
    # Path of the lychee configuration file.
    #
    # Required: false
    # Default: lychee-links.toml

    paths:
    # Paths and globs to check, one for each line, unquoted. Empty checks `.`, `*.md` and `./**/*.md`.
    #
    # Required: false
    # Default: ""

    cache:
    # Keep the lychee cache in `.lycheecache` (restore it with `actions/cache`).
    #
    # Required: false
    # Default: false

    token:
    # GitHub token for lychee, against the rate limit of github.com links. The issue report falls back to the job token.
    #
    # Required: false
    # Default: ""

    report-issue:
    # Write the report to an issue when links are broken (`true` or `false`).
    #
    # Required: false
    # Default: false

    issue-number:
    # Issue to update with the report. Empty opens a new issue.
    #
    # Required: false
    # Default: ""

    issue-title:
    # Title of the issue.
    #
    # Required: false
    # Default: Link Checker Report

    issue-labels:
    # Labels of the issue, separated by commas.
    #
    # Required: false
    # Default: report,automated issue

    issue-mention:
    # Team or user mentioned in the issue body to notify them. GitHub cannot assign an issue to a team. Empty adds no mention.
    #
    # Required: false
    # Default: @camunda/smx-medic

    image:
    # lychee container image, pinned by tag and digest.
    #
    # Required: false
    # Default: lycheeverse/lychee:0.24.2@sha256:e2d19e57cf6ab037026f20b8e449a1f30d9d7f81eef4194763aab2eab20bd28d
```
