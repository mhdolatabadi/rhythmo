#!/usr/bin/env bash
# Resolve a run without relying on the filtered workflow search index.
set -euo pipefail

workflow=$1
revision=$2
required_event=$3
run_id=${4:-}
[[ "$revision" =~ ^[0-9a-f]{40}$ ]]
workflow_id="$(gh api "repos/$GITHUB_REPOSITORY/actions/workflows/$workflow" --jq .id)"
[[ "$workflow_id" =~ ^[0-9]+$ ]]

if [[ -n "$run_id" ]]; then
  [[ "$run_id" =~ ^[0-9]+$ ]]
  runs="$(gh api "repos/$GITHUB_REPOSITORY/actions/runs/$run_id" | jq '[.]')"
else
  runs="$(gh api "repos/$GITHUB_REPOSITORY/actions/runs?per_page=100" | jq '.workflow_runs')"
fi

jq -er --argjson workflow "$workflow_id" --arg revision "$revision" --arg event "$required_event" '
  map(select(
    .workflow_id == $workflow and
    .head_sha == $revision and
    .head_branch == "main" and
    (if $event == "" then (.event == "push" or .event == "workflow_dispatch") else .event == $event end)
  ))
  | max_by(.id)
  | if . == null then "waiting" else .status + ":" + (.conclusion // "") end
' <<< "$runs"
