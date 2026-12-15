#!/usr/bin/env bash
# Runs the issue step of action.yml against a stub `gh` and checks the issue body.
set -euo pipefail

here="$(cd "$(dirname "$0")" && pwd)"
work="$(mktemp -d)"
trap 'rm -rf "${work}"' EXIT

mkdir -p "${work}/bin" "${work}/lychee"
cat > "${work}/bin/gh" <<'S'
#!/usr/bin/env bash
while [[ $# -gt 0 ]]; do
  if [[ "$1" == "--body-file" ]]; then cp "$2" "${GH_BODY_OUT}"; fi
  shift
done
S
chmod +x "${work}/bin/gh"
yq '.runs.steps[] | select(.name == "Write the report to an issue") | .run' "${here}/action.yml" > "${work}/step.sh"
echo "broken link" > "${work}/lychee/out.md"

run() {
  (cd "${work}" && PATH="${work}/bin:${PATH}" GH_BODY_OUT="${work}/body" GITHUB_REPOSITORY=o/r \
    ISSUE_TITLE=t ISSUE_LABELS=a,b ISSUE_NUMBER="$1" ISSUE_MENTION="$2" bash step.sh)
}

for number in "" 12; do
  run "${number}" "@camunda/smx-medic"
  [[ "$(head -n1 "${work}/body")" == "@camunda/smx-medic" ]] || { echo "FAIL: mention missing (issue '${number}')"; exit 1; }
  grep -q "broken link" "${work}/body" || { echo "FAIL: report missing"; exit 1; }
done

run "" ""
[[ "$(cat "${work}/body")" == "broken link" ]] || { echo "FAIL: empty mention changed the body"; exit 1; }
echo "lychee-link-check tests passed"
