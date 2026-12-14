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
case "$*" in
    *list-buckets*NextToken*) echo None ;;
    *list-buckets*)
        echo list-buckets >> "$AWS_LOG"
        printf 'protected.bucket\tprotected-bucket\tinventoryxbucket\tinventory.bucket\tprotected\tbucket\tcamunda-infraex-terraform-state\tcamunda.ie\tcamundaxie\tsuffix-camunda-infraex-terraform-state\n' ;;
    *list-object-versions*)
        if [ -f "$TEST_TMP/purged-$4" ]; then
            echo '{"Versions": []}'
        else
            echo '{"Versions": [{"Key": "state", "VersionId": "v1"}]}'
        fi ;;
    *delete-objects*)
        echo "delete-objects $4" >> "$AWS_LOG"
        touch "$TEST_TMP/purged-$4"
        echo '{}' ;;
    *delete-bucket*) echo "delete-bucket $4" >> "$AWS_LOG" ;;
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
    if [ "$2" -eq 0 ]; then
        PASS=$((PASS + 1)); echo "ok   $1"
    else
        FAIL=$((FAIL + 1)); echo "FAIL $1"; echo "$out"
    fi
}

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
    [ "$rc" -ne 0 ] && grep -q '::error::' <<< "$out" && [ ! -s "$tmp/aws.log" ]
    check "$mode Terraform keeplist aborts before S3 enumeration or deletion" $?
done

printf 'global: {S3: {exclude: {names_regex: ["^valid$", "["]}}}\n' > "$tmp/repo/.github/config/permanent_resources_audit_cloud_nuke.yml"
out=$(run good); rc=$?
[ "$rc" -ne 0 ] && grep -q 'Invalid S3 audit exclusion regex' <<< "$out" && [ ! -s "$tmp/aws.log" ]
check 'invalid audit regex aborts before S3 enumeration or deletion' $?

rm "$tmp/repo/.github/config/permanent_resources_audit_cloud_nuke.yml"
out=$(run good); rc=$?
[ "$rc" -ne 0 ] && grep -q '::error::' <<< "$out" && [ ! -s "$tmp/aws.log" ]
check 'missing audit config aborts before S3 enumeration or deletion' $?

echo "$PASS passed, $FAIL failed"
[ "$FAIL" -eq 0 ]
