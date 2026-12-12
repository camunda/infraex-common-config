#!/bin/bash
# Exercises the S3 section of aws_global_cleanup.sh against a stubbed AWS CLI
# and curl. The IAM, OIDC and Route53 sections list nothing.
#
# A bucket that is meant to stay (a shared Terraform state bucket) must never be
# emptied: delete-objects with a VersionId deletes for good, and a bucket policy
# that denies s3:DeleteBucket does not stop it.
set -uo pipefail

HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
SCRIPT="$HERE/../aws_global_cleanup.sh"
PASS=0
FAIL=0
stub="$(mktemp -d)"
calls="$stub/calls"
trap 'rm -rf "$stub"' EXIT

REMOTE_KEEPLIST='buckets:
  camunda.ie: {}
  remote-kept-bucket: {}'
DENY_DELETE='{"Statement":[{"Effect":"Deny","Principal":"*","Action":["s3:DeleteBucket"],"Resource":"arn:aws:s3:::x"}]}'
DENY_INSECURE='{"Statement":[{"Effect":"Deny","Principal":"*","Action":"s3:*","Resource":"arn:aws:s3:::x","Condition":{"Bool":{"aws:SecureTransport":"false"}}}]}'

# run <buckets> [<delete-objects mode: quiet|errors|fail>]; prints the output,
# returns the exit code. The aws calls go to $calls. Bucket policies come from
# the environment: POLICY_<bucket with - as _>, or "unreadable".
run() {
  rm -f "$stub"/*
  touch "$calls"
  cat >"$stub/aws" <<STUB
#!/bin/bash
echo "\$*" >>"$calls"
bucket=""
args=("\$@")
for i in "\${!args[@]}"; do [ "\${args[\$i]}" = --bucket ] && bucket="\${args[\$((i + 1))]}"; done
case "\$*" in
  "s3api list-buckets --output text --query Buckets[].Name") echo "$1" ;;
  *list-object-versions*)
    if [ -f "$stub/emptied-\$bucket" ]; then echo '{"RequestCharged": null, "Prefix": ""}'
    else echo '{"Versions":[{"Key":"terraform.tfstate","VersionId":"v1"},{"Key":"terraform.tfstate","VersionId":"v2"}],"DeleteMarkers":[{"Key":"old","VersionId":"m1"}]}'; fi ;;
  *delete-objects*)
    case "${2:-quiet}" in
      quiet) touch "$stub/emptied-\$bucket" ;;
      errors) echo '{"Errors":[{"Key":"terraform.tfstate","VersionId":"v1","Code":"AccessDenied"}]}' ;;
      fail) echo "An error occurred (AccessDenied) when calling the DeleteObjects operation" >&2; exit 254 ;;
    esac ;;
  *get-bucket-policy*)
    var="POLICY_\${bucket//[-.]/_}"
    policy="\${!var:-}"
    if [ -z "\$policy" ]; then echo "An error occurred (NoSuchBucketPolicy) when calling the GetBucketPolicy operation" >&2; exit 254; fi
    if [ "\$policy" = unreadable ]; then echo "An error occurred (AccessDenied) when calling the GetBucketPolicy operation" >&2; exit 254; fi
    echo "\$policy" ;;
esac
exit 0
STUB
  cat >"$stub/curl" <<STUB
#!/bin/bash
printf '%s\n' "\$REMOTE_KEEPLIST"
STUB
  chmod +x "$stub/aws" "$stub/curl"
  PATH="$stub:$PATH" DRY_RUN="${DRY_RUN:-false}" GITHUB_TOKEN=test REMOTE_KEEPLIST="${KEEPLIST-$REMOTE_KEEPLIST}" \
    bash "$SCRIPT" 2>&1
}

check() { # check <name> <status of the condition>
  if [ "$2" -eq 0 ]; then PASS=$((PASS + 1)); echo "ok   $1"; else FAIL=$((FAIL + 1)); echo "FAIL $1"; echo "$out" | grep -v '^+' | tail -20; echo "--- aws calls"; cat "$calls"; fi
}

touched() { # touched <bucket>: the bucket was listed for emptying, emptied or deleted
  grep -E "(list-object-versions|delete-objects|delete-bucket) --bucket $1( |$)" "$calls" >/dev/null
}

deleted() { # deleted <bucket>
  grep -E "delete-bucket --bucket $1$" "$calls" >/dev/null
}

out=$(run "remote-kept-bucket camunda-infraex-terraform-state camunda.ie"); rc=$?
[ "$rc" -eq 0 ] && ! touched remote-kept-bucket && ! touched camunda-infraex-terraform-state && ! touched camunda.ie
check "buckets in the remote keeplist or in the audit allowlist are not touched" $?

out=$(run "camundaxie remote-kept"); rc=$?
[ "$rc" -eq 0 ] && deleted camundaxie && deleted remote-kept
check "the keeplists match bucket names exactly" $?

out=$(POLICY_shared_state="$DENY_DELETE" run "shared-state"); rc=$?
[ "$rc" -eq 0 ] && ! touched shared-state && grep -q "::warning title=Protected S3 bucket not in the keeplist::shared-state" <<<"$out"
check "a bucket whose policy denies s3:DeleteBucket is not emptied" $?

out=$(POLICY_unknown="unreadable" run "unknown"); rc=$?
[ "$rc" -eq 0 ] && ! touched unknown && grep -q "::warning title=Protected S3 bucket" <<<"$out"
check "a bucket whose policy cannot be read is not emptied" $?

out=$(POLICY_e2e_tls="$DENY_INSECURE" run "e2e-tls e2e-nopolicy"); rc=$?
[ "$rc" -eq 0 ] && deleted e2e-tls && deleted e2e-nopolicy && grep -q "delete-objects --bucket e2e-tls" "$calls"
check "an ephemeral bucket, with no policy or a TLS-only deny, is emptied and deleted" $?

out=$(run "e2e-quiet" quiet); rc=$?
[ "$rc" -eq 0 ] && ! grep -qE "integer (expression )?expected" <<<"$out" && ! grep -q "could not fully empty" <<<"$out" \
  && [ "$(grep -c "delete-objects --bucket e2e-quiet" "$calls")" -eq 1 ] && deleted e2e-quiet
check "an empty (quiet) delete-objects result counts as no error" $?

for mode in errors fail; do
  out=$(run "e2e-$mode" "$mode"); rc=$?
  [ "$rc" -eq 0 ] && grep -q "Warning: could not .*empty bucket e2e-$mode" <<<"$out" \
    && [ "$(grep -c "delete-objects --bucket e2e-$mode" "$calls")" -eq 1 ]
  check "delete-objects that $mode stops emptying the bucket with a warning" $?
done

out=$(DRY_RUN=true run "e2e-dry camunda-infraex-terraform-state"); rc=$?
[ "$rc" -eq 0 ] && ! grep -qE "delete-objects|delete-bucket" "$calls" \
  && grep -q "\[DRY RUN\] Would delete 3 object version(s)/delete marker(s) from the first page of bucket e2e-dry" <<<"$out" \
  && ! grep -q "bucket camunda-infraex-terraform-state (and continue" <<<"$out"
check "a dry run deletes nothing and skips the kept buckets" $?

for keeplist in 'buckets: {}' ''; do
  out=$(KEEPLIST="$keeplist" run "e2e-any"); rc=$?
  [ "$rc" -ne 0 ] && ! touched e2e-any
  check "a remote keeplist '$keeplist' stops the run before any bucket is touched" $?
done

echo "$PASS passed, $FAIL failed"
[ "$FAIL" -eq 0 ]
