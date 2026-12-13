#!/usr/bin/env bash
# Fetches kubemoot/release-actions at the commit pinned in tapes/tool-versions
# (RELEASE_ACTIONS_COMMIT) into DIR, so the documentation checks run the shared scripts instead
# of a copy. A DIR already at that commit is left alone, without a fetch. RELEASE_ACTIONS_REPO
# names another repository URL or path (the tests use a local one). Fails when the commit
# cannot be fetched or the checkout is not that commit.
#   scripts/install-release-actions.sh DIR
set -euo pipefail

root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
# shellcheck source=tapes/tool-versions
. "$root/tapes/tool-versions"
me="install-release-actions"
dir="${1:?usage: install-release-actions.sh DIR}"
repo="${RELEASE_ACTIONS_REPO:-https://github.com/kubemoot/release-actions.git}"
commit="$RELEASE_ACTIONS_COMMIT"

if [[ "$(git -C "$dir" rev-parse HEAD 2>/dev/null || true)" == "$commit" ]]; then
  echo "${me}: release-actions ${commit:0:7} already installed"
  exit 0
fi
rm -rf "$dir"
mkdir -p "$dir"
git -C "$dir" init -q
git -C "$dir" fetch -q --depth 1 "$repo" "$commit"
git -C "$dir" checkout -q --detach FETCH_HEAD
[[ "$(git -C "$dir" rev-parse HEAD)" == "$commit" ]] || { echo "${me}: checkout is not ${commit}" >&2; exit 1; }
echo "${me}: installed release-actions ${commit:0:7} in ${dir}"
