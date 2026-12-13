#!/usr/bin/env bash
# Resolves the docs candidate a staged commit is checked as, and prints its commit: the newest
# docs-v*-rc.* tag that is an ancestor of the staged commit (a staged commit that changed no site
# file is served by an earlier candidate). When the staged commit has its own candidate build still
# running (a "Release Docs Site" run for exactly this commit) it waits for that run to end, by state,
# and fails at once if it failed: the candidate then does not exist, and no preview will serve it.
#   scripts/resolve-preview-candidate.sh STAGED_COMMIT
# Env: WAIT_REPO (the checkout holding the tags, default .), GH_REPO and GH_TOKEN (for gh),
#   WAIT_INTERVAL (seconds between reads of the run, default 20), WAIT_DEADLINE (safety net, default 3600).
# Exit: 0 the candidate commit on standard output, 1 no candidate exists, 3 the candidate's build failed, 2 usage.
set -euo pipefail

staged="${1:-}"
[[ "$staged" =~ ^[0-9a-f]{40}$ ]] || { echo "usage: resolve-preview-candidate.sh STAGED_COMMIT (a full sha)" >&2; exit 2; }
repo="${WAIT_REPO:-.}"
interval="${WAIT_INTERVAL:-20}"
deadline="${WAIT_DEADLINE:-3600}"

# run_state: "none", "running", "success" or "failure" for the candidate build of the staged commit.
run_state() {
  local runs
  runs="$(gh run list --workflow release-docs.yaml --commit "$staged" --json status,conclusion --limit 20)"
  jq -r '
    if length == 0 then "none"
    elif any(.[]; .conclusion == "success") then "success"
    elif any(.[]; .status != "completed") then "running"
    else "failure" end' <<<"$runs"
}

state="$(run_state)"
while [[ "$state" = running ]]; do
  ((SECONDS < deadline)) || { echo "resolve-preview-candidate: the candidate build of ${staged} did not end within ${deadline}s" >&2; exit 1; }
  echo "resolve-preview-candidate: the candidate build of ${staged} is running" >&2
  sleep "$interval"
  state="$(run_state)"
done
if [[ "$state" = failure ]]; then
  echo "resolve-preview-candidate: the candidate build of ${staged} failed; no preview will serve it" >&2
  exit 3
fi

tag="$(git -C "$repo" tag --list 'docs-v[0-9]*-rc.*' --merged "$staged" | sort -V | tail -n 1)"
[[ -n "$tag" ]] || { echo "resolve-preview-candidate: no docs candidate tag is an ancestor of ${staged}" >&2; exit 1; }
git -C "$repo" rev-list -n 1 "$tag"
