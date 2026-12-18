# infraex-common-config

Common configurations like Renovate and GitHub actions owned by the InfraEx team.

Required to be public to allow usage in public-facing repositories.

## Usage

Create a file `.github/renovate.json5`:

```json5
{
  $schema: "https://docs.renovatebot.com/renovate-schema.json",
  extends: ["github>camunda/infraex-common-config:default.json5"],
}
```

### Image cooldown

Renovate opens an update of a container image, or of a chart in an OCI registry, 7 days after its
release (`minimumReleaseAge`), as the SMX Security Risk Map asks for images that Camunda does not
build. Camunda images (`camunda/*`, `ghcr.io/camunda/*`, `registry.camunda.cloud/*` except
`registry.camunda.cloud/vendor-ee/*`) and advisory fixes (vulnerability alerts) have no delay. These
are package rules, so for image updates they replace a top-level `minimumReleaseAge` of the
repository. A repository that needs another wait sets it in a package rule of its own.

Only Docker Hub gives Renovate a release timestamp. An update from another registry, for example
`quay.io`, `ghcr.io` or `docker.elastic.co`, and an update from the Bitnami Premium feeds
(`custom.bitnami-*`) waits under "Pending Approval" on the Dependency Dashboard. A person checks its
release date and ticks its box there when it is at least 7 days old, or at once for a security fix.
Renovate then opens the PR, and the PR goes through the usual checks. This includes base-image
patches that a repository picks up daily, for example `quay.io/keycloak/keycloak` and
`registry.camunda.cloud/vendor-ee/keycloak` in camunda/keycloak. Renovate asks for the approval of a
whole branch, so each of these updates gets a branch of its own and does not hold back the other
updates of `patch-grouped` or `minor-grouped`. A group that a repository defines after the preset
must exclude these images for the same reason.

### Runtime patches

Patch releases of Go, Node.js and Python take the vulnerability-alert path:

- Scope: patch updates of `go`, `golang`, `node` and `python`: the asdf `.tool-versions` pin, the `go`
  directive of `go.mod`, the images, and the versions of `actions/setup-go`, `actions/setup-node` and
  `actions/setup-python`.
- One PR for each runtime: `go-runtime`, `node-runtime` and `python-runtime`. Patch and minor updates
  are separate (`separateMinorPatch`), so a patch stays on this path when a newer minor exists.
- Settings: the preset marks these updates as vulnerability alerts (`isVulnerabilityAlert`), as
  Renovate's own `security:php2shell` preset does for PHP. They get no schedule, no minimum release
  age, immediate PR creation, the label `security`, and the separate limit budget of vulnerability
  alerts.
- Limit: Renovate has no advisories for these pins, except for the `toolchain` directive of `go.mod`,
  which OSV covers as `stdlib` when a repository sets `osvVulnerabilityAlerts`. Renovate cannot tell
  a security patch from another patch, so every patch takes this path.
- Override: a repository rule after the preset that sets `schedule`, `minimumReleaseAge` or
  `prCreation` for these dependencies replaces these settings. A top-level `minimumReleaseAge` of the
  repository does not apply to them. A repository that disables these updates gets none.
- Volume: patch updates stay on for maintenance branches, so a runtime patch opens one PR for each
  runtime on each `stable/*` branch, on the day of the release.
- Floating tags: an image with a floating tag, for example `node:24-alpine@sha256:...`, gets a
  runtime patch as a `digest` update, which is not on this path.

### Version Annotations

The preset ships a custom manager that updates versions written anywhere -- shell scripts,
Terraform, Go, YAML, `justfile`, `.tool-versions` -- when they are annotated with a comment
naming the datasource and the dependency:

```yaml
# renovate: datasource=docker depName=camunda/keycloak versioning=regex:^quay-optimized-(?<major>\d+)\.(?<minor>\d+)\.(?<patch>\d+)$
image: docker.io/camunda/keycloak:quay-optimized-26.7.0
```

Two rules:

- **The version must be on the line immediately after the annotation.** A comment in between
  breaks the match, and the annotation then updates nothing.
- **The version must be the last quoted run on its line, or the last thing on the line.**
  `default = "1.36" # major.minor` works, `VERSION=1.36 extra` does not.

Beyond `datasource` and `depName`, the annotation accepts `versioning`, `registryUrl`,
`extractVersion` and `depType`, in any order. Unknown `key=value` pairs are ignored.

The value can be quoted (`VERSION="1.2.3"`, `default = "~> 1.15.0"`,
`helpers.GetEnv("HELM_CHART_VERSION", "14.8.0")`), unquoted behind a `=` or `:`
(`VERSION=1.2.3`, `version: 1.2.3`, `image: repo/name:tag`, with an `@sha256:` digest
updated alongside the tag), or separated by whitespace only (`.tool-versions` entries,
YAML list items). A leading `release-` is stripped from the version, since it belongs to
the file rather than to what the datasource publishes.

Neither failure announces itself -- an annotation that matches nothing looks exactly like one
that works, and one that matches twice only shows up as a duplicate line on the Dependency
Dashboard -- so `lint-global` checks them. The `renovate annotations` job applies this
preset's own `customManagers` to the calling repository and fails on any annotation that
does not extract exactly one dependency. It checks nothing and passes when the first Renovate
configuration file that exists, in the order of the
[Renovate documentation](https://docs.renovatebot.com/configuration-options/), does not name
the repository `camunda/infraex-common-config` in its own `extends`, names it only in entries
that `ignorePresets` also lists, or when there is none.

It also warns, without failing, when the version an annotation extracts cannot match its own
`versioning=regex:` -- `15-dev-latest` against `^15(\.(?<minor>\d+))?(\.(?<patch>\d+))?$`,
for instance. Renovate drops such a value as invalid, so the annotation updates nothing; that
is sometimes deliberate and temporary, which is why it warns rather than blocks. Locally:

```shell
just check-renovate-annotations   # this repository
python3 .github/workflows/scripts/check_renovate_annotations.py --preset default.json5 --root ../some-other-repo
```

### Bucket Usage

By default, any bucket not listed in <https://github.com/camunda/infraex-terraform/blob/main/aws/s3-buckets.yml> will be deleted during the daily cleanup.
For temporary tests or work, use `general-purpose-bucket-that-will-not-be-deleted`, but ensure manual cleanup to avoid data accumulation.

### Region Usage for Cloud Providers

#### CI Regions

CI Regions are designated specifically for **Continuous Integration (CI) tests**. Resources in these regions are deleted nightly as part of routine maintenance. Please ensure that these regions are used exclusively for CI-related tests.

##### AWS Regions

| Region     | Identifier | Cleanup Schedule |
|------------|------------|------------------|
| EU (London)| eu-west-2  | Daily @5AM       |
| EU (Paris) | eu-west-3  | Daily @5AM       |
| EU (Zurich)| eu-central-2 | Daily @5AM     |

`eu-central-2` is the third daily region, added for the multi-region reference architectures: three regions is the smallest topology where a Camunda Zeebe cluster keeps its Raft quorum after losing one region.

##### Azure Regions

| Region         | Identifier   | Cleanup Schedule       |
|----------------|--------------|-------------------------|
| Sweden Central | swedencentral| Daily @5AM              |

#### Weekly Work Regions

Weekly Work Regions provide a **temporary environment** for projects that require resources to be retained for the duration of a work week. These regions are ideal for projects that span multiple days without requiring nightly cleanup.

To keep the environment organized, all resources in these regions are automatically cleaned up every week. This ensures that resources do not persist beyond their intended use, making the regions ready for new projects each week.

##### AWS Regions

| Region              | Identifier   | Cleanup Schedule |
|---------------------|--------------|------------------|
| EU (Stockholm)      | eu-north-1   | Saturday @5AM    |
| EU (Milan)          | eu-south-1   | Saturday @5AM    |
| US East (N. Virginia) | us-east-1 | Saturday @5AM    |
| US East (Ohio) | us-east-2 | Saturday @5AM    |

`eu-south-1` gives multi-region work a fourth region that survives a work week.

##### Azure Regions

| Region         | Identifier   | Cleanup Schedule          |
|----------------|--------------|-------------------------|
| Spain Central  | spaincentral | Saturday @5AM     |


#### Opt-in Regions

`eu-central-2` (Zurich) and `eu-south-1` (Milan) are AWS **opt-in** regions: regions launched after 20 March 2019 are disabled by default and must be enabled on the account before anything can be created in them. Every other region above predates that cutoff and is enabled by default, which AWS does not allow to be disabled.

[Terraform](https://github.com/camunda/infraex-terraform/blob/main/aws/regions.tf) manages both opt-ins. The [weekly IAM cleanup](.github/workflows/scripts/aws_global_cleanup.sh) keeps `smx-terraform-region-reader` by exact name so local Terraform plans can read both Region statuses.

Enable an opt-in region there **before** adding it to a cleanup schedule. The cleanup does not tolerate a region it cannot reach: it fails loudly, which is deliberate. A region that stops being reachable is not being swept, and a disabled region keeps incurring charges for resources that are no longer visible — that must page someone, not degrade quietly.

#### Permanent Regions

Permanent Regions are designated for **persistent resources** that fall outside the scope of CI testing. This includes resources such as S3 buckets, Lambda functions, and reference architectures, all of which are critical for ongoing infrastructure and operational requirements.

To facilitate resource management, we distinguish between **reference architectures** and other permanent resources, allowing for easier cleanup and a clearer understanding of resource allocation.

All configurations are maintained in [Terraform](https://github.com/camunda/infraex-terraform/tree/main/aws).

##### AWS Regions

| Region         | Identifier   | Use Case                |
|----------------|--------------|-------------------------|
| EU (Frankfurt) | eu-central-1 | Permanent resources     |
| EU (Ireland)   | eu-west-1    | Reference architectures |

##### Azure Regions

| Region         | Identifier   | Use Case                |
|----------------|--------------|-------------------------|
| West Europe    | westeurope   | Permanent resources     |

##### Weekly Permanent Resources Audit

A weekly audit runs every **Sunday at 22:00 UTC** to identify all resources in permanent regions. This audit:
- Runs cleanup tools in **dry-run mode** (no resources are deleted)
- Posts a summary of discovered resources to Slack channel `#internal` (C05S0M7KG6A)
- Helps track resource growth and identify potential orphaned resources
- Skips AWS resources younger than `AUDIT_MIN_AGE_HOURS` (48h), such as the S3 buckets of CI tests that the weekly global cleanup deletes on Saturday. 48h fits the Sunday run: a manual run from Tuesday to Friday still reports the CI buckets created since the last cleanup.

A PR that changes the workflow or its configuration runs the audit too, unless a bot such as Renovate opened or updated it.

This provides visibility into the permanent infrastructure without affecting any resources.

###### S3 buckets (global audit)

S3 uses a single, account-wide global namespace and every bucket is pinned to one home region. The per-region audit therefore **excludes S3** and a dedicated `aws-s3-global-audit` job lists all buckets once (`aws s3api list-buckets`) and compares them against the allowlist.

This avoids a blind spot: auditing S3 per-region would silently skip any bucket whose home region is excluded from the per-region matrix (e.g. `us-east-1`, see `AWS_EXCLUDED_REGIONS`). Approved buckets are regexes under `global.S3.exclude.names_regex` in [`.github/config/permanent_resources_audit_cloud_nuke.yml`](.github/config/permanent_resources_audit_cloud_nuke.yml), regardless of region.

###### Approved resources

Approved AWS resources are cloud-nuke exclude rules (`names_regex`, `tags`) in [`.github/config/permanent_resources_audit_cloud_nuke.yml`](.github/config/permanent_resources_audit_cloud_nuke.yml). For each region, the audit merges `all.config` with `regions.<region>.config`, passes the result to cloud-nuke with `--config`, and turns `regions.<region>.exclude_resource_types` into `--exclude-resource-type` (GuardDuty and SecurityHub take no name rule). cloud-nuke does not list an excluded resource, so the audit does not count it; the report of each region prints the rules instead. The default VPC and its resources are ignored by ID.

Approved Azure resource groups are regexes in [`.github/config/permanent_resources_azure_allowlist.yml`](.github/config/permanent_resources_azure_allowlist.yml).

###### ELBv2 target groups (quota headroom)

cloud-nuke does not report ELBv2 target groups. Target groups created for Kubernetes Services of type `LoadBalancer` (OpenShift router, ingress-nginx, Contour, Submariner, ...) are left behind when their load balancer or cluster is deleted, and they silently accumulate until they reach the regional **Target Groups per Region** quota (default 3000). Hitting the cap breaks new ingress load balancer creation with a `TooManyTargetGroups` error.

The audit therefore counts, per permanent region, the total and orphaned (unattached) target groups and compares them against the regional quota. It posts a Slack warning when utilization reaches `ELBV2_TG_USAGE_WARN_PERCENT` (default 80%) of the quota, or when the number of orphaned target groups reaches `ELBV2_TG_ORPHAN_WARN` (default 50). In the CI regions, these orphaned target groups are deleted automatically by the [nightly cleanup](.github/workflows/aws_nightly_cleanup.yml).

## Tools and hooks without third-party dependencies

A repository pins its tools in `.tool-versions` and installs them with [`tooling/install-tools.sh`](tooling/README.md)
or the action `.github/actions/asdf-install-tooling`. Neither uses asdf plugins: each tool comes from its vendor's
release page. The hooks in [`.pre-commit-hooks.yaml`](.pre-commit-hooks.yaml) run these tools, so a caller needs only
this repository in its `.pre-commit-config.yaml`:

```yaml
repos:
    - repo: https://github.com/camunda/infraex-common-config
      rev: <release tag>
      hooks:
          - id: trailing-whitespace
          - id: actionlint
          - id: shellcheck
```

[`tooling/README.md`](tooling/README.md) lists the tool that each hook needs and the hook that it replaces.

## Baseline

The job `baseline` of [`lint-global.yml`](.github/workflows/lint-global.yml) runs the hook list
[`baseline/.pre-commit-config.yaml`](baseline/.pre-commit-config.yaml) on every caller. It checks
out this repository at `job.workflow_sha` into `.infraex-common-config` and runs
`pre-commit run --config .infraex-common-config/baseline/.pre-commit-config.yaml --all-files` in
the root of the caller. The job `baseline` fails when the repository of the caller has the path
`.infraex-common-config`. The hook list and the linter configurations come from this repository,
so no file of the caller changes them. The workflow has no input to skip or select a hook. A
repository can add hooks and jobs of its own. A caller needs no `.pre-commit-config.yaml` of its
own: without one in its root, the job `lint` installs no tool, runs no hook and passes with a
notice. With one, `lint` runs it with the `pre-commit` version that `.tool-versions` pins.

| Hook | Checks | Rules |
|---|---|---|
| `action-pin-spacing` | one space before the version comment of a pinned action | the same pattern as in [`.pre-commit-hooks.yaml`](.pre-commit-hooks.yaml) |
| actionlint | workflows, and their `run:` blocks with shellcheck | defaults |
| zizmor | workflows, actions and pre-commit files, severity `high` | defaults, `--no-config` |
| shellcheck | shell scripts, not `.bats` test files | defaults without `SC1091`, `--norc`, `--external-sources` |
| golangci-lint | each Go module: each tracked `go.mod` outside `testdata`, `fixtures` and `vendor` | [`baseline/.golangci.yml`](baseline/.golangci.yml) |
| ruff | Python, lint only | default rule set, `--isolated` |
| hadolint | Dockerfiles | [`baseline/.hadolint.yaml`](baseline/.hadolint.yaml) |
| `terraform fmt` | Terraform formatting | - |
| tflint | Terraform modules | [`baseline/.tflint.hcl`](baseline/.tflint.hcl) |

The hooks do not read the linter configuration of the caller: `.golangci.yml`, `.shellcheckrc`,
`ruff.toml`, `pyproject.toml`, `.hadolint.yaml`, `.tflint.hcl` and `zizmor.yml`. The one exception
is `.github/actionlint.yaml`, which actionlint reads for the labels of self-hosted runners.

The job `zizmor-online` runs zizmor on the files of the zizmor hook with the online audits, which
the hook cannot run without a token. For example, `known-vulnerable-actions` finds an action whose
pinned commit is a release with a security advisory. It does not check a commit that no tag points
to. The dependency graph records an action pinned by SHA with the
SHA as its version, so Dependabot alerts cannot match it to the version range of an advisory. The job
runs only zizmor, with the read-only `GITHUB_TOKEN` of the run and without the caller's
`zizmor.yml`, at severity `high`.

The hook list does not check files below a folder with the name `testdata`, `fixtures` or
`vendor`. tflint is the exception: it starts when the repository has a `.tf` or `.tf.json` file
outside these folders, and with `--recursive` it then lints every folder that is not hidden.

shellcheck runs with `SC1091` ("Not following") off, because that finding depends on which files
pre-commit passes to the same shellcheck call, and pre-commit splits the files by the CPU count of
the machine. It runs with `--external-sources`, so that it follows each `source` file that it can
resolve in every call, and a finding such as `SC2154` does not depend on the batch either.

golangci-lint runs the `standard` linters, `gocognit` and `gocyclo` with the limit 30, `funlen`
with 250 lines, `nolintlint` and `gofmt`, with the exclusion preset `std-error-handling`. The
three limits and the deprecation check `SA1019` do not apply to `_test.go` files.

hadolint runs without `DL3008` and `DL3018`: the baseline does not require a version pin for an
operating system package in `apt-get install` or `apk add`. A repository that wants these pins
adds its own hadolint hook.

To keep an old finding, suppress it inline and give the reason:

| Tool | Suppression |
|---|---|
| shellcheck, also in a `run:` block | `# shellcheck disable=SC2053 # <reason>` |
| golangci-lint | `//nolint:gocognit // <reason>` |
| ruff | `# noqa: F401  # <reason>` |
| hadolint | `# hadolint ignore=DL3003 # <reason>` |
| tflint | `# tflint-ignore: terraform_naming_convention # <reason>` |
| zizmor | `# zizmor: ignore[dangerous-triggers]`, with the reason on the line above |

actionlint has no inline suppression for its own rules: `paths` in `.github/actionlint.yaml`
ignores an error in one file. `terraform fmt` has no suppression: format the file.

The hook list ignores two actionlint 1.7.12 errors for all callers: `property "workflow_sha" is
not defined` (and `workflow_repository`, `workflow_ref`, `workflow_file_path`), because actionlint
does not know these documented `job` properties, and `label "ubuntu-26.04" is unknown`, because
actionlint does not know this GitHub-hosted runner label
([rhysd/actionlint#682](https://github.com/rhysd/actionlint/issues/682)).

To change a rule, open a pull request in this repository that changes `baseline/`. The job
`baseline` of that pull request runs the changed hook list on this repository. The hooks run
tools that the job installs from [`baseline/.tool-versions`](baseline/.tool-versions), and Renovate
updates the versions there. The job `baseline` installs pre-commit and Go from the caller's
`.tool-versions`. The caller must pin `pre-commit` there, or the job fails.
Without a `golang` pin, the job uses the newest `go.mod` version as the Go toolchain.

## Dependency review

The job `dependency review` of [`lint-global.yml`](.github/workflows/lint-global.yml) runs
[`actions/dependency-review-action`](https://github.com/actions/dependency-review-action) on pull
requests and merge groups. It compares the dependency graph of the base and the head, and fails
when the change adds a dependency version with a known vulnerability of severity `high` or
`critical`, in the runtime, development or unknown scope. It does not check out the caller and needs only `contents: read`. On a push or a manual
run, the job is skipped. In a caller whose job calling `lint-global.yml` has the id `lint`, the check is
`lint / dependency review`. When the head snapshot of the dependency graph is missing or stale, the
job waits and tries again instead of comparing an incomplete diff. A private or internal caller needs GitHub Advanced Security, or the
action cannot read the dependency graph.

## CI trust boundary

A job that runs repository-supplied code must not hold a GitHub write credential.

"Repository-supplied code" is broader than it looks. It is not only the scripts in the
tree: it is the tool definitions of `tooling/` (the caller no longer names asdf plugins), pre-commit hooks named by
`.pre-commit-config.yaml`, terraform providers, `go mod tidy`, anything a build resolves
from a lockfile. On a `pull_request` run all of it comes from the contributor's branch,
which for a Renovate pull request means it comes from whatever the dependency update
pulled in. INC-7027 was a malicious payload in a dependency update; it only had to be
proposed, not merged.

Pinning actions to a SHA does not address this. Pinning fixes *which* code runs, not what
that code can reach once it runs.

### The rule

- A job that runs repository code holds no App token, no `secrets.*` it does not strictly
  need, and sets `persist-credentials: false` so its own `GITHUB_TOKEN` is not left in
  `.git/config` for that code to find.
- The credential lives in a separate job that runs only SHA-pinned third-party actions.
- Installation tokens name `repositories:` explicitly rather than relying on the token
  action's default.
- The token is minted last, after any untrusted input has been handled, so it is not alive
  while that happens and no hook can have planted a `PATH` shim or `BASH_ENV` first.
- Work crosses the boundary as data, not as execution: the unprivileged job emits a patch
  artifact, the privileged one applies it. Applying a patch does not execute it, and
  `git apply` refuses paths outside the work tree.

### The shared implementation

[`commit-patch-global.yml`](.github/workflows/commit-patch-global.yml) is the privileged
half. It downloads the patch, refuses what it should not commit, applies it, mints a
repository-scoped token and commits through the API.

```yaml
jobs:
    build:
        # runs the repository's code; no write credential, no App token
        # uploads its result as a patch artifact
        ...

    commit:
        needs: build
        if: needs.build.outputs.has_changes == 'true'
        permissions:
            contents: read
            id-token: write # Vault OIDC/JWT auth
        uses: camunda/infraex-common-config/.github/workflows/commit-patch-global.yml@<sha>
        with:
            artifact-name: ${{ needs.build.outputs.artifact_name }}
            head-sha: ${{ github.event.pull_request.head.sha }}
            head-ref: ${{ github.event.pull_request.head.ref }}
            commit-message: 'chore: apply automated fixes'
        secrets:
            vault-addr: ${{ secrets.VAULT_ADDR }}
            vault-jwt-path: ${{ secrets.VAULT_JWT_PATH }}
            vault-jwt-role: ${{ secrets.VAULT_JWT_ROLE }}
            vault-jwt-audience: ${{ secrets.VAULT_JWT_AUDIENCE }}
```

Callers outside SMX must set `vault-secret-path` (and the `vault-github-app-*-key` inputs if
the key names differ) to their own GitHub App secret; the default is the SMX one,
`secret/data/products/smx/ci/github-app-smx-misc`.

Tune `max-patch-bytes`, `max-changed-lines` and `refuse-paths-regex` to the producing job:
a formatter's output should stay small and human-readable, a generator rewriting a fixture
corpus legitimately runs to megabytes. The guards bound a runaway and refuse patches the
commit step would silently corrupt; they are not an injection defence, since a hostile
patch needs three lines rather than a large one.

### What this does not fix

Two residuals, worth stating so the boundary is not read as stronger than it is.

On `pull_request`, GitHub evaluates the workflow file **from the head branch**. Anyone
with push access can therefore edit the privileged job itself. That is irreducible for any
workflow holding a secret, and is bounded by fork pull requests receiving no secrets at
all, plus review of anything touching `.github/`.

If the unprivileged job keeps a Vault login for cloud credentials, and that Vault role can
read the path where the GitHub App private key lives, branch code that exfiltrates it can
mint a token regardless. Splitting the jobs removes the token sitting next to the code; it
does not remove that path. Where it applies, scope the Vault role away from the App key.

## vault-secrets

The composite action `.github/actions/vault-secrets` reads KV secrets with the same GitHub OIDC login and exports them as masked environment variables. It replaces `hashicorp/vault-action` for callers that cannot use third-party actions. The calling job needs `id-token: write`.

```yaml
- uses: camunda/infraex-common-config/.github/actions/vault-secrets@<release SHA> # <version>
  with:
    url: ${{ secrets.VAULT_ADDR }}
    role: ${{ secrets.VAULT_JWT_ROLE }}
    path: ${{ secrets.VAULT_JWT_PATH }}
    jwt_audience: ${{ secrets.VAULT_JWT_AUDIENCE }}
    secrets: |
      secret/data/team/ci MY_KEY | MY_ENV;
```

The secrets are also in the JSON step output `secrets`. Set `export_env: false` to skip the environment export and read `fromJSON(steps.<id>.outputs.secrets).MY_ENV` instead.

## Composite actions that replace third-party actions

SMX repositories may use only `actions/*`, `github/*`, `camunda/*` and local actions. These composite actions replace the third-party actions they used. Each folder has a `README.md` with its inputs.

| Action | Replaces |
| --- | --- |
| `azure-login` | `azure/login` (OIDC) |
| `install-oc` | `redhat-actions/openshift-tools-installer` |
| `lychee-link-check` | `lycheeverse/lychee-action` and `peter-evans/create-issue-from-file` |
| `matrix-outputs-write` | `cloudposse/github-action-matrix-outputs-write` (read with `camunda/infra-global-github-actions/matrix-outputs-read`) |
| `retry` | `nick-fields/retry` |
| `slack-post-message` | `slackapi/slack-github-action` (`chat.postMessage`) |
| `teleport-tbot` | `teleport-actions/setup` and `teleport-actions/auth-k8s` |

## Vault login for callers

The Slack actions (`report-failure-on-slack`, `report-warning-on-slack`) and the workflows
`commit-patch-global`, `release-global` (with `app-token`), `lint-global` and
`copilot-review-global`, and `opensre-triage-global` log in to Vault with GitHub OIDC.
To migrate a caller, in this order:

1. **Grant `id-token: write` to the calling job.** Without it, `commit-patch-global` stops at
   startup, and the Slack actions and `release-global` fail with an explicit error. A notifier job
   runs only on `failure()`, so its error appears on that run and not on a green pull request:
   migrate the callers before you take the major update.
2. Provide `VAULT_ADDR` as a secret. `opensre-triage-global` also accepts a variable or its
   default.
3. Provide `VAULT_JWT_PATH`, `VAULT_JWT_ROLE` and `VAULT_JWT_AUDIENCE`. They are not secret values.
   The reusable workflows read the secret of that name first, then the organization or repository
   variable of the same name, so a caller that defines them as variables passes nothing. The Slack
   actions take them as inputs: pass `${{ secrets.VAULT_JWT_PATH || vars.VAULT_JWT_PATH }}`.
   `opensre-triage-global` also has defaults for these settings.
4. Outside SMX, also set the secret path and key inputs to your own secret.

When `vault-secret-path` is under `secret/data/products/smx/`, which the defaults are, the actions
and workflows log in with the SMX role `github-actions-smx-ci` and ignore the caller's
`VAULT_JWT_ROLE`. An SMX caller then needs only `VAULT_ADDR`, `VAULT_JWT_PATH` and
`VAULT_JWT_AUDIENCE`. For `opensre-triage-global`, the OpenRouter and Slack paths each select
the SMX role independently.

## OpenSRE CI triage

[`opensre-triage-global.yml`](.github/workflows/opensre-triage-global.yml) diagnoses recent
failed CI jobs and posts unverified suggestions to Slack. Review its
[data sharing](.github/actions/opensre-triage/README.md#data-sharing) before calling it.

Create a scheduled and manually dispatched caller like this. Replace `<sha>` with the full
commit SHA of a release that contains the workflow.

```yaml
---
name: OpenSRE CI triage

on:
    schedule:
        - cron: '*/15 * * * *'
    workflow_dispatch:

permissions: {}

jobs:
    triage:
        permissions:
            actions: read
            contents: read
            id-token: write
        uses: camunda/infraex-common-config/.github/workflows/opensre-triage-global.yml@<sha> # <version>
        secrets:
            VAULT_ADDR: ${{ secrets.VAULT_ADDR || vars.VAULT_ADDR || 'https://vault.int.camunda.com' }}
            VAULT_JWT_PATH: ${{ secrets.VAULT_JWT_PATH || vars.VAULT_JWT_PATH || 'github-actions-camunda' }}
            VAULT_JWT_ROLE: ${{ secrets.VAULT_JWT_ROLE || vars.VAULT_JWT_ROLE || 'github-actions-smx-ci' }}
            VAULT_JWT_AUDIENCE: ${{ secrets.VAULT_JWT_AUDIENCE || vars.VAULT_JWT_AUDIENCE || 'camunda-vault' }}
```

The Vault settings use the secret first, then the organization or repository variable, then the
default shown. The workflow reads `OPENROUTER_API_KEY` from
`secret/data/products/smx/ci/opensre` and `SLACK_BOT_TOKEN` from
`secret/data/products/smx/ci/slack` by default. Override `vault-secret-path` and
`vault-slack-secret-path` for other teams; the selected role for each login must be able to read its
path. Each path under `secret/data/products/smx/` forces `github-actions-smx-ci` for its Vault login,
regardless of `VAULT_JWT_ROLE`. See the [triage README](.github/actions/opensre-triage/README.md)
for inputs and limits.

## Release

[`release-global.yml`](.github/workflows/release-global.yml) publishes a semver GitHub Release
with generated notes when the default branch has commits since the newest published `X.Y.Z`
release. It refuses a tag that exists at another commit, and publishes a draft left by an
earlier run when the draft targets the same commit.

```yaml
---
name: Release

on:
    schedule:
        - cron: 17 9 * * 1-5
    workflow_dispatch:
        inputs:
            bump:
                type: choice
                options: [patch, minor, major]
                default: patch
            dry_run:
                type: boolean
                default: false

concurrency:
    group: release
    cancel-in-progress: false

permissions: {}

jobs:
    release:
        permissions:
            contents: write
        uses: camunda/infraex-common-config/.github/workflows/release-global.yml@<sha> # <version>
        with:
            bump: ${{ inputs.bump || 'patch' }}
            dry-run: ${{ inputs.dry_run || false }}
```

- A tag ruleset that protects the release tags blocks GITHUB_TOKEN. Set `app-token: true` and
  pass the `VAULT_ADDR` and `VAULT_JWT_*` secrets to create the release with the SMX - Misc App,
  then add the App as a bypass actor of the ruleset. `contents: read` plus `id-token: write`
  (Vault OIDC login) is then enough.
  Callers outside SMX must set `vault-secret-path` (and `vault-github-app-id-key` /
  `vault-github-app-private-key-key` if the key names differ) to their own App secret; the default
  is the SMX one, `secret/data/products/smx/ci/github-app-smx-misc`.

## Copilot code review

The `copilot_code_review` ruleset rule requests a Copilot review on every pull request to the
branches it targets. It has no author filter: its only parameters are `review_on_push` and
`review_draft_pull_requests`, and a ruleset bypass actor does not stop the request. Every
Renovate pull request then gets a review.

[`copilot-review-global.yml`](.github/workflows/copilot-review-global.yml) requests the review
from a workflow instead:

- On `opened` and `ready_for_review`, for a pull request that is not a draft and whose author
  is not in `skip-authors` (default `renovate[bot]`, `dependabot[bot]` and `smx-misc[bot]`).
- On `labeled` with `ai-review`, for any pull request, drafts and skipped authors included.
  Remove the label and add it again to request a new review.

A `labeled` event for any other label runs in its own concurrency group, so it never cancels
a pending request.

```yaml
---
name: Copilot review

on:
    # no checkout in this file; it calls the pinned shared review workflow
    pull_request_target: # zizmor: ignore[dangerous-triggers]
        types: [opened, ready_for_review, labeled]

permissions: {}

jobs:
    copilot-review:
        permissions:
            issues: read
            id-token: write # Vault OIDC/JWT auth of the failure notification
            pull-requests: write
        uses: camunda/infraex-common-config/.github/workflows/copilot-review-global.yml@<sha> # <version>
        with:
            skip-authors: '["renovate[bot]", "smx-misc[bot]"]'
            slack-channel-id: <channel-id> # optional: default #team-smx-alerts or #team-smx-test, `none` to disable
        secrets:
            VAULT_ADDR: ${{ secrets.VAULT_ADDR }}
            VAULT_JWT_PATH: ${{ secrets.VAULT_JWT_PATH }}
            VAULT_JWT_ROLE: ${{ secrets.VAULT_JWT_ROLE }}
            VAULT_JWT_AUDIENCE: ${{ secrets.VAULT_JWT_AUDIENCE }}
```

- Grant `id-token: write` to the calling job first: the Vault login of the failure notification fails without it. `VAULT_JWT_PATH`, `VAULT_JWT_ROLE` and `VAULT_JWT_AUDIENCE` may be organization variables instead of secrets.
- Callers outside SMX must set `vault-secret-path` (and `vault-slack-token-key` if the key
  differs) to their own team's Slack bot token secret. The default is the SMX one,
  `secret/data/products/smx/ci/slack`.
- `pull_request_target` keeps fork pull requests covered, because a `pull_request` run from a
  fork gets a read-only token. The workflow checks out nothing, so no pull request code runs
  next to the write token. The caller ignores the zizmor audit `dangerous-triggers` inline, because
  the baseline does not read the repository's `zizmor.yml`.
- `pull_request_target` runs the caller from the pull request's base branch. A branch without
  the caller gets no automatic review: backport the caller to every branch that needs one.
- Remove the `copilot_code_review` rule from the repository's rulesets once the caller is on
  the default branch. Until then the ruleset still requests a review for the skipped authors.
- Billing: GitHub bills a review that a bot requests to the organization, not to the pull
  request author's Copilot entitlement
  ([Copilot code review](https://docs.github.com/en/copilot/concepts/agents/code-review)). The
  request comes from `github-actions[bot]`, so this applies to every review the workflow
  requests. Nothing changes where the organization already bills Copilot code review to
  itself.

## crev review

[`crev-review-global.yml`](.github/workflows/crev-review-global.yml) runs a
[crev](https://github.com/camunda/crev) review of a pull request when a person comments `/crev`
on it. The review is advisory: crev posts a COMMENT review with inline findings, its escalation
label and the `crev/escalation` status, and it never approves.

- `guard` checks that the commenter has `triage` or a higher role on the repository, and that
  the pull request head is a branch of the same repository. It runs before any job reads a
  secret, because `issue_comment` runs with the repository secrets also for pull requests from
  forks. When both checks pass, it reacts with :eyes: to the `/crev` comment, so the requester
  sees that the review started.
- `secrets` logs in to Vault and wraps the OpenRouter key into a single-use token with
  `vault-wrapped-secrets`. It runs no crev and no pull request code.
- `review` unwraps the key, runs crev in the crev container image without posting, and stores
  `review.json`. It has no Vault login and no `id-token: write`, as
  [Vault Secrets in Agentic Workflows](https://github.com/camunda/infra-core/blob/stage/docs/vault/vault-secrets-in-agentic-workflows.md)
  requires for a job that runs an agent. The crev verifier uses `verifier-model`, and the other
  agents use `model`. It fails when the pull request head changed after `guard`
  read it. The job has a read-only token.
- `publish` has no OpenRouter key. It posts the review from the same run with
  `crev --from-review`, which refuses the review when the head, the base branch or the
  repository changed.
- `report` comments on the pull request when `secrets`, `review` or `publish` fails, and asks for
  a new `/crev` comment. "Re-run failed jobs" does not rerun `secrets`, so `review` fails at the
  unwrap: the wrap token is single-use and expires after 5 minutes.

```yaml
---
name: crev review

on:
    # The guard job of crev-review-global.yml rejects commenters below triage
    issue_comment: # zizmor: ignore[dangerous-triggers]
        types: [created]

permissions: {}

jobs:
    crev:
        if: github.event.issue.pull_request && (github.event.comment.body == '/crev' || startsWith(github.event.comment.body, '/crev '))
        permissions:
            contents: read
            id-token: write # Vault OIDC login for the OpenRouter key
            issues: write # escalation label
            packages: read # pull the crev image from GHCR
            pull-requests: write # post the review
            statuses: write # crev/escalation status
        uses: camunda/infraex-common-config/.github/workflows/crev-review-global.yml@ecfc5f760287533aa47f5a79b9d6e36508c76cc2 # 3.0.8
        with:
            model: deepseek/deepseek-v4.1-flash
            verifier-model: z-ai/glm-5.3
```

- The caller ignores the zizmor audit `dangerous-triggers` inline: anyone can post the
  comment, but `guard` admits only a commenter with `triage` or a higher role and only a
  branch of the same repository. The `review` job checks out the pull request head, and the
  crev agents can run its code with the OpenRouter key and the read-only token in their
  environment. Only people with write access to the repository can put that code there.
- infraex-terraform creates this caller in each SMX repository with a release pin. Renovate in
  the repository updates the pin. The `secrets` job logs in to Vault as `github-actions-smx-ci`
  and reads `OPENROUTER_API_KEY` from
  `secret/data/products/smx/ci/openrouter`. The role lists the SMX repositories, so a caller
  needs no Vault secrets. Passed `VAULT_*` secrets and `vault-secret-path` override the defaults.
- When the crev container package (`ghcr.io/camunda/crev`) is not public, add the repository
  under the package's Actions access with the read role. Otherwise `docker login` works but the
  pull fails.
- `model` is an OpenRouter model ID from the Camunda workspace, without the
  `openrouter-camunda/` prefix. Set `openrouter-base-url` to the EU host for a model that the
  workspace serves only there.
