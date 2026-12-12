#!/bin/bash

set -euxo pipefail

# Default value for DRY_RUN is false
DRY_RUN=${DRY_RUN:-false}

SKIP_ROLES=(
  "AWS*"
  "AmazonEKS*"
  "lambda_exec_role*"
  "ManagedOpenShift*"
  "OrganizationAccountAccessRole*"
  "aws-ec2-spot-fleet-tagging-role*"
  "ref-arch-*"
  "Wiz*"
  # Managed by IT through CloudFormation StackSets: never delete
  "stacksets-exec-*"
  "StackSet-*"
  "ExpelAssumeRole"
  "VigieAccessRole"
  "doitintl_dci_cloudconnect"
  "doit-cloudflow-camunda-connection"
)

SKIP_POLICIES=(
  "*/AWS*"
  "*/AmazonEKS*"
  "*/ManagedOpenShift*"
  "*/OrganizationAccountAccessRole*"
  "*/ref-arch*"
  "*/Wiz*"
  # Managed by IT through CloudFormation StackSets: never delete
  "*/ExpelAccessPolicy"
  "*/StackSet-*"
)

# Parse arguments
while [[ "$#" -gt 0 ]]; do
    case $1 in
        --dry-run) DRY_RUN=true ;;
        *) echo "Unknown parameter passed: $1"; exit 1 ;;
    esac
    shift
done

# Function to execute a command or simulate it if DRY_RUN is true
execute_or_simulate() {
    local cmd="$1"
    if [ "$DRY_RUN" = true ]; then
        echo "[DRY RUN] Would execute: $cmd"
    else
        eval "$cmd"
    fi
}

# Function to paginate through AWS CLI output
paginate() {
    local command="$1"
    local query="$2"
    local output=""
    local next_token=""

    while : ; do
        # Execute the command with the next token if it exists
        if [ -z "$next_token" ]; then
            output=$($command --output text --query "$query" || true)
        else
            output=$($command --output text --query "$query" --starting-token "$next_token" || true)
        fi

        # If output is empty, break the loop
        if [ -z "$output" ]; then
            break
        fi

        echo "$output"

        # Get the next token from the command output
        next_token=$($command --output text --query 'NextToken' 2>/dev/null | head -1 || true)

        if [ "$next_token" = "None" ] || [ -z "$next_token" ]; then
            break
        fi
    done
}

# Function to empty a bucket, including every object version and delete marker.
# `aws s3 rm --recursive` only removes the *current* version of each object, so
# versioned buckets keep their noncurrent versions and delete markers and then
# fail to delete with "BucketNotEmpty". This purges everything in batches.
empty_bucket() {
    local bucket="$1"

    if [ "$DRY_RUN" = true ]; then
        # Still exercise the read path (list-object-versions + payload build) so
        # the logic is validated on PR dry-runs, but never delete: inspect only
        # the first page and report what would be removed.
        local listing
        if ! listing=$(aws s3api list-object-versions --bucket "$bucket" --max-items 1000 --output json 2>&1); then
            echo "[DRY RUN] Warning: failed to list object versions for bucket $bucket: ${listing}"
            return 0
        fi
        local count=0
        if [ -n "$listing" ]; then
            local payload
            payload=$(echo "$listing" | jq -c '{Objects: [(.Versions // []) + (.DeleteMarkers // []) | .[] | {Key, VersionId}][0:1000], Quiet: true}')
            count=$(echo "$payload" | jq '.Objects | length')
        fi
        echo "[DRY RUN] Would delete $count object version(s)/delete marker(s) from the first page of bucket $bucket (and continue until empty)"
        return 0
    fi

    while : ; do
        local listing
        # Distinguish an AWS API failure (AccessDenied, throttling, transient
        # error) from a genuinely empty result: on failure, warn (with the AWS
        # error) and stop rather than silently treating the bucket as empty.
        if ! listing=$(aws s3api list-object-versions --bucket "$bucket" --max-items 1000 --output json 2>&1); then
            echo "Warning: failed to list object versions for bucket $bucket: ${listing}; leaving it for manual cleanup"
            break
        fi
        if [ -z "$listing" ]; then
            break
        fi

        local payload
        payload=$(echo "$listing" | jq -c '{Objects: [(.Versions // []) + (.DeleteMarkers // []) | .[] | {Key, VersionId}][0:1000], Quiet: true}')

        local count
        count=$(echo "$payload" | jq '.Objects | length')
        if [ "$count" -eq 0 ]; then
            break
        fi

        echo "Deleting $count object version(s)/delete marker(s) from bucket $bucket"
        # Branch on the command's exit status so a hard API failure surfaces the
        # AWS error text instead of an empty result. On failure, bail out (the
        # subsequent delete-bucket then reports the problem) rather than looping.
        local result
        if ! result=$(aws s3api delete-objects --bucket "$bucket" --delete "$payload" --output json 2>&1); then
            echo "Warning: could not empty bucket $bucket (delete-objects failed): ${result}; leaving it for manual cleanup"
            break
        fi

        # Also stop if some objects could not be deleted (e.g. object lock /
        # retention); otherwise we would loop forever on the same items.
        local errors
        # With "Quiet": true a full success prints nothing, and jq prints
        # nothing for an empty input: count that as zero errors.
        errors=$(echo "$result" | jq '.Errors // [] | length' 2>/dev/null || echo 1)
        errors=${errors:-0}
        if [ "$errors" -gt 0 ]; then
            echo "Warning: could not fully empty bucket $bucket ($errors object error(s)); leaving it for manual cleanup"
            break
        fi
    done
}

echo "Deleting additional global resources..."

echo "Deleting IAM Users"
# Delete Users
usernames=$(paginate "aws iam list-users" "Users[].UserName")

if [ -n "$usernames" ]; then
    read -r -a usernames_array <<< "$(echo "$usernames" | tr '\n' ' ')"

    for username in "${usernames_array[@]}"
    do
        if [[ "$username" == "tf-automation-user" ]]; then
            echo "Skipping user: $username (tf-automation-user)"
            continue
        fi

        echo "Processing user: $username"
        attached_policy_arns=$(paginate "aws iam list-attached-user-policies --user-name $username" "AttachedPolicies[].PolicyArn")

        if [ -n "$attached_policy_arns" ]; then
            read -r -a attached_policy_arns_array <<< "$(echo "$attached_policy_arns" | tr '\n' ' ')"
            for policy_arn in "${attached_policy_arns_array[@]}"
            do
                echo "Detaching policy $policy_arn from user $username"
                execute_or_simulate "aws iam detach-user-policy --user-name $username --policy-arn $policy_arn"
            done
        fi

        inline_policy_names=$(paginate "aws iam list-user-policies --user-name $username" "PolicyNames")
        if [ -n "$inline_policy_names" ]; then
            read -r -a inline_policy_names_array <<< "$(echo "$inline_policy_names" | tr '\n' ' ')"
            for policy_name in "${inline_policy_names_array[@]}"
            do
                echo "Deleting inline policy $policy_name from user $username"
                execute_or_simulate "aws iam delete-user-policy --user-name $username --policy-name $policy_name"
            done
        fi

        access_key_ids=$(paginate "aws iam list-access-keys --user-name $username" "AccessKeyMetadata[].AccessKeyId")
        if [ -n "$access_key_ids" ]; then
            read -r -a access_key_ids_array <<< "$(echo "$access_key_ids" | tr '\n' ' ')"
            for access_key_id in "${access_key_ids_array[@]}"
            do
                echo "Deleting access key $access_key_id for user $username"
                execute_or_simulate "aws iam delete-access-key --user-name $username --access-key-id $access_key_id"
            done
        fi

        echo "Deleting user: $username"
        execute_or_simulate "aws iam delete-user --user-name $username"
    done
fi

echo "Deleting IAM Roles"
# Detach permissions and profile instances and delete IAM roles
role_names=$(paginate "aws iam list-roles" "Roles[].RoleName")

if [ -n "$role_names" ]; then
    read -r -a role_names_array <<< "$(echo "$role_names" | tr '\n' ' ')"

    for role_name in "${role_names_array[@]}"
    do
        skip=false
        # Skip roles prefixed that we want to keep
        for pattern in "${SKIP_ROLES[@]}"; do
            # shellcheck disable=SC2053 # SKIP_ROLES holds glob patterns
            if [[ "$role_name" == $pattern ]]; then
                echo "Skipping role: $role_name"
                skip=true
                break
            fi
        done

        if [ "$skip" = true ]; then
            continue
        fi

        echo "Removing instance profiles and policies of role: $role_name"
        attached_policy_arns=$(paginate "aws iam list-attached-role-policies --role-name $role_name" "AttachedPolicies[].PolicyArn")

        if [ -n "$attached_policy_arns" ]; then
            read -r -a attached_policy_arns_array <<< "$(echo "$attached_policy_arns" | tr '\n' ' ')"

            for policy_arn in "${attached_policy_arns_array[@]}"
            do
                echo "Removing attached policy: $policy_arn"
                execute_or_simulate "aws iam detach-role-policy --role-name $role_name --policy-arn $policy_arn"
            done
        fi

        inline_policy_names=$(paginate "aws iam list-role-policies --role-name $role_name" "PolicyNames")

        if [ -n "$inline_policy_names" ]; then
            read -r -a inline_policy_names_array <<< "$(echo "$inline_policy_names" | tr '\n' ' ')"

            for policy_name in "${inline_policy_names_array[@]}"
            do
                echo "Deleting role policy: $policy_name"
                execute_or_simulate "aws iam delete-role-policy --role-name $role_name --policy-name $policy_name"
            done
        fi

        instance_profile_names=$(paginate "aws iam list-instance-profiles-for-role --role-name $role_name" "InstanceProfiles[].InstanceProfileName")

        if [ -n "$instance_profile_names" ]; then
            read -r -a instance_profile_names_array <<< "$(echo "$instance_profile_names" | tr '\n' ' ')"

            for instance_profile_name in "${instance_profile_names_array[@]}"
            do
                echo "Removing instance profile: $instance_profile_name"
                execute_or_simulate "aws iam remove-role-from-instance-profile --instance-profile-name $instance_profile_name --role-name $role_name"
            done
        fi

        echo "Deleting role: $role_name"
        execute_or_simulate "aws iam delete-role --role-name $role_name"
    done
fi

echo "Deleting IAM Policies"
# Delete Policies
iam_policies=$(paginate "aws iam list-policies --scope Local" "Policies[].Arn")

if [ -n "$iam_policies" ]; then
    read -r -a iam_policies_array <<< "$(echo "$iam_policies" | tr '\n' ' ')"

    for iam_policy in "${iam_policies_array[@]}"
    do
        skip=false
        # Skip policies prefixed that we want to keep
        for pattern in "${SKIP_POLICIES[@]}"; do
            # shellcheck disable=SC2053 # SKIP_POLICIES holds glob patterns
            if [[ "$iam_policy" == $pattern ]]; then
                echo "Skipping policy: $iam_policy"
                skip=true
                break
            fi
        done

        if [ "$skip" = true ]; then
            continue
        fi

        echo "Deleting policy: $iam_policy"

        # Delete all non-default policy versions first (required before policy deletion)
        policy_versions=$(aws iam list-policy-versions --policy-arn "$iam_policy" --query 'Versions[?!IsDefaultVersion].VersionId' --output text 2>/dev/null || true)
        if [ -n "$policy_versions" ] && [ "$policy_versions" != "None" ]; then
            for version_id in $policy_versions; do
                echo "Deleting policy version $version_id from $iam_policy"
                execute_or_simulate "aws iam delete-policy-version --policy-arn $iam_policy --version-id $version_id"
            done
        fi

        execute_or_simulate "aws iam delete-policy --policy-arn $iam_policy"
    done
fi

echo "Deleting S3 Buckets"

# A bucket is kept when it is in either keeplist:
# - the canonical keeplist of infraex-terraform (exact bucket names);
# - the S3 allowlist of the permanent resources audit in this repository
#   (anchored regexes), so approving a bucket for the audit also protects it here.
S3_BUCKETS_URL="https://raw.githubusercontent.com/camunda/infraex-terraform/refs/heads/main/aws/s3-buckets.yml"
AUDIT_CONFIG="$(dirname "${BASH_SOURCE[0]}")/../../config/permanent_resources_audit_cloud_nuke.yml"

keeplist=$(curl -fsS -H "Authorization: token $GITHUB_TOKEN" "$S3_BUCKETS_URL" | yq eval '.buckets | keys | .[]' -)
declare -A keeplist_buckets=()
while read -r name; do
    [ -n "$name" ] && keeplist_buckets["$name"]=1
done <<< "$keeplist"

audit_regexes=()
while read -r regex; do
    [ -n "$regex" ] && audit_regexes+=("$regex")
done <<< "$(yq eval '.global.S3.exclude.names_regex[]' "$AUDIT_CONFIG")"

# An empty keeplist would delete every bucket of the account: fail closed.
if [ "${#keeplist_buckets[@]}" -eq 0 ] || [ "${#audit_regexes[@]}" -eq 0 ]; then
    echo "::error title=Empty S3 keeplist::$S3_BUCKETS_URL gave ${#keeplist_buckets[@]} bucket(s) and $AUDIT_CONFIG ${#audit_regexes[@]} regex(es); refusing to delete any bucket"
    exit 1
fi

bucket_is_kept() {
    local bucket="$1" regex
    [ -n "${keeplist_buckets[$bucket]+x}" ] && return 0
    for regex in "${audit_regexes[@]}"; do
        [[ "$bucket" =~ $regex ]] && return 0
    done
    return 1
}

# A bucket whose policy denies s3:DeleteBucket is meant to stay (a shared
# Terraform state bucket, for one). Emptying it first would destroy its data and
# then fail on delete-bucket anyway. Returns 0 when the bucket must be left alone:
# when a Deny statement covers s3:DeleteBucket, or when the policy cannot be read.
# A Deny that only enforces TLS (conditions on aws:SecureTransport or
# s3:TlsVersion) protects nothing from deletion and is ignored.
bucket_policy_denies_delete() {
    local bucket="$1" policy
    if ! policy=$(aws s3api get-bucket-policy --bucket "$bucket" --query Policy --output text 2>&1); then
        if [[ "$policy" == *NoSuchBucketPolicy* ]]; then
            return 1
        fi
        echo "Warning: could not read the policy of bucket $bucket: ${policy}"
        return 0
    fi
    # IAM actions are case-insensitive and may hold * and ? wildcards.
    echo "$policy" | jq -e '
        def covers: ascii_downcase | gsub("\\*"; ".*") | gsub("\\?"; ".") as $re
            | "s3:deletebucket" | test("^" + $re + "$");
        def list: if type == "array" then .[] else . end;
        def tls_only: (.Condition // {}) | [.[] | keys[] | ascii_downcase]
            | length > 0 and all(. == "aws:securetransport" or . == "s3:tlsversion");
        [.Statement | list | select(.Effect == "Deny" and (tls_only | not))
            | if has("NotAction") then ([.NotAction | list | covers] | any | not)
              else ([.Action | list | covers] | any) end]
        | any' >/dev/null 2>&1 && return 0
    # A policy that is not valid JSON cannot be checked: keep the bucket.
    echo "$policy" | jq -e . >/dev/null 2>&1 || return 0
    return 1
}

bucket_ids=$(paginate "aws s3api list-buckets" "Buckets[].Name")

if [ -n "$bucket_ids" ]; then
    read -r -a buckets <<< "$(echo "$bucket_ids" | tr '\n' ' ')"

    for bucket in "${buckets[@]}"
    do
        if bucket_is_kept "$bucket"; then
            echo "Bucket $bucket is in the keeplist, skipping deletion."
        elif bucket_policy_denies_delete "$bucket"; then
            echo "::warning title=Protected S3 bucket not in the keeplist::$bucket has a bucket policy that denies s3:DeleteBucket (or one that cannot be read); skipping it. Add it to $S3_BUCKETS_URL and $AUDIT_CONFIG."
        else
            echo "Emptying bucket (all object versions and delete markers): $bucket"
            empty_bucket "$bucket"

            echo "Deleting bucket: $bucket"
            execute_or_simulate "aws s3api delete-bucket --bucket $bucket"
        fi
    done
fi

echo "Deleting IAM Identity Providers"
identity_providers=$(paginate "aws iam list-open-id-connect-providers" "OpenIDConnectProviderList[].Arn")

if [ -n "$identity_providers" ]; then
    read -r -a identity_providers_array <<< "$(echo "$identity_providers" | tr '\n' ' ')"

    for provider in "${identity_providers_array[@]}"
    do
        if [[ "$provider" == *DO_NOT_DELETE* ]]; then
            echo "Skipping provider: $provider (marked as DO_NOT_DELETE)"
            continue
        fi

        echo "Deleting identity provider: $provider"
        execute_or_simulate "aws iam delete-open-id-connect-provider --open-id-connect-provider-arn $provider"
    done
fi

echo "Deleting orphaned Route53 Hosted Zones"
# Delete Route53 Hosted Zones that appear to be orphaned from deleted clusters
# Patterns: *.hypershift.local, rosa.*.openshiftapps.com (but NOT camunda.ie or other legitimate zones)
# Note: The .+ in the regex requires at least one character (e.g., rosa.abc123.openshiftapps.com),
#       ensuring we don't accidentally match "rosa.openshiftapps.com" if it existed.
# Skip zones with DO_NOT_DELETE in their name
hosted_zones=$(paginate "aws route53 list-hosted-zones" "HostedZones[].{Id:Id,Name:Name}" || true)

if [ -n "$hosted_zones" ]; then
    echo "$hosted_zones" | while read -r zone_id zone_name; do
        # Remove /hostedzone/ prefix from zone_id
        zone_id="${zone_id/\/hostedzone\//}"

        # Skip zones that don't match orphan patterns
        if [[ ! "$zone_name" =~ \.hypershift\.local\.$ ]] && [[ ! "$zone_name" =~ ^rosa\..+\.openshiftapps\.com\.$ ]]; then
            echo "Skipping hosted zone: $zone_name (not matching orphan patterns)"
            continue
        fi

        # Skip protected zones
        if [[ "$zone_name" == *DO_NOT_DELETE* ]]; then
            echo "Skipping hosted zone: $zone_name (protected)"
            continue
        fi

        echo "Processing orphaned hosted zone: $zone_name ($zone_id)"

        # Delete all record sets except NS and SOA (required before zone deletion)
        record_sets=$(aws route53 list-resource-record-sets --hosted-zone-id "$zone_id" --query "ResourceRecordSets[?Type != 'NS' && Type != 'SOA']" --output json || true)

        if [ -n "$record_sets" ] && [ "$record_sets" != "[]" ]; then
            # Create a change batch to delete all non-NS/SOA records
            change_batch=$(echo "$record_sets" | jq '{Changes: [.[] | {Action: "DELETE", ResourceRecordSet: .}]}')

            if [ "$(echo "$change_batch" | jq '.Changes | length')" -gt 0 ]; then
                echo "Deleting record sets in hosted zone: $zone_name"
                if [ "$DRY_RUN" = true ]; then
                    echo "[DRY RUN] Would delete $(echo "$change_batch" | jq '.Changes | length') record sets"
                else
                    if ! aws route53 change-resource-record-sets --hosted-zone-id "$zone_id" --change-batch "$change_batch"; then
                        echo "Warning: failed to delete some record sets in hosted zone: $zone_name ($zone_id)"
                        echo "The hosted zone may not be ready for deletion."
                    fi
                fi
            fi
        fi

        # Verify that no non-NS/SOA records remain before attempting to delete the hosted zone
        if [ "$DRY_RUN" != true ]; then
            remaining_record_sets=$(aws route53 list-resource-record-sets --hosted-zone-id "$zone_id" --query "ResourceRecordSets[?Type != 'NS' && Type != 'SOA']" --output json || true)
            if [ -n "$remaining_record_sets" ] && [ "$remaining_record_sets" != "[]" ]; then
                echo "Skipping deletion of hosted zone: $zone_name ($zone_id) - non-NS/SOA record sets still present"
                continue
            fi
        fi
        echo "Deleting hosted zone: $zone_name"
        execute_or_simulate "aws route53 delete-hosted-zone --id $zone_id"
    done
fi
