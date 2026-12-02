#!/usr/bin/env bash
set -euo pipefail

tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT
cd "$(dirname "$0")/.."
export PATH="$tmp:$PATH" GITHUB_REPOSITORY=example/rhythmo
export REVISION=1234567890123456789012345678901234567890

cat > "$tmp/gh" <<'STUB'
#!/usr/bin/env bash
set -eu
case "$2" in
  */workflows/ci.yml) echo 10 ;;
  */workflows/images.yml) echo 20 ;;
  */runs/100)
    jq -n --arg sha "$REVISION" '
      {id: 100, workflow_id: 10, event: "push", head_branch: "main",
       head_sha: $sha, status: "completed", conclusion: "success"}'
    ;;
  */runs\?per_page=100)
    jq -n --arg sha "$REVISION" '
      {workflow_runs: [
        {id: 103, workflow_id: 20, event: "workflow_dispatch", head_branch: "main",
         head_sha: $sha, status: "completed", conclusion: "success"},
        {id: 102, workflow_id: 10, event: "pull_request", head_branch: "main",
         head_sha: $sha, status: "completed", conclusion: "success"},
        {id: 101, workflow_id: 10, event: "push", head_branch: "other",
         head_sha: $sha, status: "completed", conclusion: "success"},
        {id: 100, workflow_id: 10, event: "push", head_branch: "main",
         head_sha: $sha, status: "completed", conclusion: "failure"}
      ]}'
    ;;
  *) exit 1 ;;
esac
STUB
chmod +x "$tmp/gh"

state() { bash scripts/deploy-workflow-state.sh "$@"; }
[[ "$(state ci.yml "$REVISION" push 100)" == completed:success ]]
[[ "$(state ci.yml "$REVISION" push)" == completed:failure ]]
[[ "$(state ci.yml "$REVISION" workflow_dispatch 100)" == waiting ]]
[[ "$(state images.yml "$REVISION" '' 100)" == waiting ]]
[[ "$(state images.yml "$REVISION" '')" == completed:success ]]
[[ "$(state ci.yml 0000000000000000000000000000000000000000 push 100)" == waiting ]]
echo 'Deployment workflow identity checks passed'
