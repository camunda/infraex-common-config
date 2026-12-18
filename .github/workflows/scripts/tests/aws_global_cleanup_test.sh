#!/bin/bash
# Exercise the global cleanup with stubbed AWS and GitHub, without cloud access.
set -uo pipefail

HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
mkdir -p "$tmp/bin" "$tmp/repo/.github/workflows/scripts" "$tmp/repo/.github/config"
cp "$HERE/../aws_global_cleanup.sh" "$tmp/repo/.github/workflows/scripts/"
cp "$HERE/../../../config/permanent_resources_audit_cloud_nuke.yml" "$tmp/audit.yml"

cat > "$tmp/bin/curl" <<'STUB'
#!/bin/bash
[ "$1" = -fsS ] || exit 1
case "$MOCK_CURL_MODE" in
    good) printf 'buckets:\n  protected.bucket: {}\n  protected-bucket: {}\n  inventoryxbucket: {}\n' ;;
    empty) printf 'buckets: {}\n' ;;
    malformed) printf 'buckets: [\n' ;;
    failure) printf 'buckets:\n  protected.bucket: {}\n'; exit 22 ;;
esac
STUB

cat > "$tmp/bin/aws" <<'STUB'
#!/bin/bash
command="$1 $2"
bucket=""
previous=""
for arg in "$@"; do
    if [ "$previous" = --bucket ]; then bucket="$arg"; fi
    previous="$arg"
done
case "$command" in
    'iam list-users'|'iam list-policies') ;;
    'iam list-roles')
        if [ "${MOCK_IAM_MODE:-}" = github ] && [[ " $* " != *' NextToken '* ]]; then
            echo 'smx-github-actions-ci smx-terraform-region-reader smx-terraform-region-reader-temp other-role'
        fi ;;
    'iam list-attached-role-policies'|'iam list-role-policies'|'iam list-instance-profiles-for-role') ;;
    'iam delete-role') echo "delete-role ${*: -1}" >> "$AWS_LOG" ;;
    'iam list-open-id-connect-providers')
        if [[ " $* " == *' NextToken '* ]]; then echo None
        elif [ "${MOCK_IAM_MODE:-}" = github ]; then echo 'arn:aws:iam::123:oidc-provider/token.actions.githubusercontent.com arn:aws:iam::123:oidc-provider/example'
        else echo 'arn:aws:iam::123:oidc-provider/example'; fi ;;
    'iam delete-open-id-connect-provider') printf 'delete-oidc\ndelete-oidc %s\n' "${*: -1}" >> "$AWS_LOG" ;;
    'route53 list-hosted-zones')
        if [[ " $* " == *' NextToken '* ]]; then echo None; else echo 'Z123 test.hypershift.local.'; fi ;;
    'route53 list-resource-record-sets') echo '[]' ;;
    'route53 delete-hosted-zone') echo delete-hosted-zone >> "$AWS_LOG" ;;
    's3api list-buckets')
        if [[ " $* " == *' NextToken '* ]]; then echo None; exit 0; fi
        echo list-buckets >> "$AWS_LOG"
        printf 'protected.bucket\tprotected-bucket\tinventoryxbucket\tinventory.bucket\tprotected\tbucket\tcamunda-infraex-terraform-state\tcamunda.ie\tcamundaxie\tsuffix-camunda-infraex-terraform-state\n' ;;
    's3api list-object-versions')
        if [ -f "$TEST_TMP/purged-$bucket" ]; then
            echo '{"Versions": []}'
        else
            echo '{"Versions": [{"Key": "state", "VersionId": "v1"}]}'
        fi ;;
    's3api delete-objects')
        echo "delete-objects $bucket" >> "$AWS_LOG"
        touch "$TEST_TMP/purged-$bucket"
        echo '{}' ;;
    's3api delete-bucket') echo "delete-bucket $bucket" >> "$AWS_LOG" ;;
    *) echo "unknown AWS call: $*" | tee -a "$AWS_LOG" >&2; exit 1 ;;
esac
STUB
chmod +x "$tmp/bin/aws" "$tmp/bin/curl"

PASS=0
FAIL=0
run() {
    : > "$tmp/aws.log"
    rm -f "$tmp"/purged-*
    PATH="$tmp/bin:$PATH" AWS_LOG="$tmp/aws.log" TEST_TMP="$tmp" MOCK_CURL_MODE="$1" GITHUB_TOKEN=test DRY_RUN=false \
        bash "$tmp/repo/.github/workflows/scripts/aws_global_cleanup.sh" 2>&1
}
check() {
    if [ "$2" -eq 0 ] && ! grep -q '^unknown AWS call:' "$tmp/aws.log"; then
        PASS=$((PASS + 1)); echo "ok   $1"
    else
        FAIL=$((FAIL + 1)); echo "FAIL $1"; echo "$out"
    fi
}
skipped_s3_and_continued() {
    [ "$rc" -ne 0 ] && grep -q '::error::.*skipping S3 cleanup' <<< "$out" &&
        ! grep -Eq '^(list-buckets|delete-objects|delete-bucket)' "$tmp/aws.log" &&
        grep -Fxq delete-oidc "$tmp/aws.log" && grep -Fxq delete-hosted-zone "$tmp/aws.log" &&
        grep -q 'S3 cleanup was skipped; other global cleanup sections completed' <<< "$out"
}

: > "$tmp/aws.log"
out=$(AWS_LOG="$tmp/aws.log" TEST_TMP="$tmp" "$tmp/bin/aws" unknown command 2>&1); rc=$?
stub_check=1
if [ "$rc" -ne 0 ] && [[ "$out" == *'unknown AWS call: unknown command'* ]]; then
    stub_check=0
fi
: > "$tmp/aws.log"
check 'AWS stub rejects unknown calls' "$stub_check"

cp "$tmp/audit.yml" "$tmp/repo/.github/config/permanent_resources_audit_cloud_nuke.yml"
out=$(run good); rc=$?
[ "$rc" -eq 0 ] &&
    ! grep -Eq '^delete-(objects|bucket) (protected\.bucket|protected-bucket|inventoryxbucket|camunda-infraex-terraform-state|camunda\.ie)$' "$tmp/aws.log" &&
    grep -Fxq 'delete-objects protected' "$tmp/aws.log" && grep -Fxq 'delete-bucket protected' "$tmp/aws.log" &&
    grep -Fxq 'delete-bucket bucket' "$tmp/aws.log" && grep -Fxq 'delete-bucket inventory.bucket' "$tmp/aws.log" &&
    grep -Fxq 'delete-bucket camundaxie' "$tmp/aws.log" &&
    grep -Fxq 'delete-bucket suffix-camunda-infraex-terraform-state' "$tmp/aws.log"
check 'exact keeplist and audit regex matches are kept; unknown buckets are emptied and deleted' $?

for mode in empty malformed failure; do
    out=$(run "$mode"); rc=$?
    skipped_s3_and_continued
    check "$mode Terraform keeplist skips S3 and continues global cleanup" $?
done

for pattern in '^[foo$' 'unanchored' '^unanchored' 'unanchored$' '^.*$' '^.+$' '^(.+)$' '^((.*))$' \
    '^bucket\d+$' '^bucket\w+$' '^bucket\s+$' '^bucket\b$' '^(?:bucket)$' \
    '^bucket.*?$' '^bucket.+?$' '^bucket??$' '^bucket{1,2}?$' '^bucket$|other$'; do
    printf "global: {S3: {exclude: {names_regex: ['^valid$', '%s']}}}\n" "$pattern" > "$tmp/repo/.github/config/permanent_resources_audit_cloud_nuke.yml"
    out=$(run good); rc=$?
    skipped_s3_and_continued && grep -q 'S3 audit exclusion regex' <<< "$out"
    check "invalid or unsafe audit regex $pattern skips S3 and continues global cleanup" $?
done

printf 'global: {S3: {exclude: {names_regex: ["^valid$\\n^other$"]}}}\n' > "$tmp/repo/.github/config/permanent_resources_audit_cloud_nuke.yml"
out=$(run good); rc=$?
skipped_s3_and_continued
check 'multiline audit regex skips S3 and continues global cleanup' $?

rm "$tmp/repo/.github/config/permanent_resources_audit_cloud_nuke.yml"
out=$(run good); rc=$?
skipped_s3_and_continued
check 'missing audit config skips S3 and continues global cleanup' $?

cp "$tmp/audit.yml" "$tmp/repo/.github/config/permanent_resources_audit_cloud_nuke.yml"
out=$(MOCK_IAM_MODE=github run good); rc=$?
[ "$rc" -eq 0 ] &&
    grep -Fxq 'delete-oidc arn:aws:iam::123:oidc-provider/example' "$tmp/aws.log" &&
    ! grep -Fq 'token.actions.githubusercontent.com' "$tmp/aws.log" &&
    grep -Fxq 'delete-role other-role' "$tmp/aws.log" &&
    ! grep -Fxq 'delete-role smx-github-actions-ci' "$tmp/aws.log"
check 'the GitHub Actions OIDC provider and the smx-github-actions roles are kept' $?

[ "$rc" -eq 0 ] &&
    ! grep -Fxq 'delete-role smx-terraform-region-reader' "$tmp/aws.log" &&
    grep -Fxq 'delete-role smx-terraform-region-reader-temp' "$tmp/aws.log"
check 'the Terraform Region reader is kept but a similarly named role is deleted' $?

echo "$PASS passed, $FAIL failed"
[ "$FAIL" -eq 0 ]
