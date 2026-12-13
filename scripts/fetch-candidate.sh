#!/usr/bin/env bash
# Fetches the candidate commit of a repository the release is about to publish, read-only: a
# blobless clone of a public repository (history without file contents, then only the files of the
# one commit), checked out at the newest rc tag that is an ancestor of main, at the tip of main, or
# at the newest published (final) tag. The tags are resolved by the code Publish Release uses,
# release-actions' release-lib.sh (rl_latest_rc, rl_latest_final: strict X.Y.Z semver, sort -V),
# sourced from the pinned release-actions checkout RELEASE_LIB names, never a copy.
# Prints "COMMIT TAG" (TAG is "main" for the tip).
#   scripts/fetch-candidate.sh REPO_URL SPEC DEST          (RELEASE_LIB=/path/to/release-lib.sh)
#     SPEC  a tag prefix such as v or docs-v: the newest PREFIX X.Y.Z-rc.N tag that is an ancestor of main
#           main: the tip of main
#           final:PREFIX: the newest final PREFIX X.Y.Z tag that is an ancestor of main
# Exit: 0 fetched, 1 no such tag, 2 usage, a missing release-lib, or the clone failed.
set -euo pipefail

url="${1:-}"
spec="${2:-}"
dest="${3:-}"
[[ -n "$url" && -n "$spec" && -n "$dest" ]] || { echo "usage: fetch-candidate.sh REPO_URL TAG_PREFIX|main|final:PREFIX DEST" >&2; exit 2; }
[[ -r "${RELEASE_LIB:-}" ]] || { echo "fetch-candidate: RELEASE_LIB must name the release-actions release-lib.sh" >&2; exit 2; }
git clone -q --filter=blob:none --no-checkout "$url" "$dest" || { echo "fetch-candidate: cannot clone $url" >&2; exit 2; }
cd "$dest"
# shellcheck source=/dev/null
. "$RELEASE_LIB"
case "$spec" in
  main) ref=main ;;
  final:*) ref="$(rl_latest_final "${spec#final:}" origin/main)" ;;
  *) ref="$(rl_latest_rc "$spec" origin/main)" ;;
esac
[[ -n "$ref" ]] || { echo "fetch-candidate: no ${spec} tag is an ancestor of main in $url" >&2; exit 1; }
if [[ "$ref" = main ]]; then git checkout -q --detach origin/main; else git checkout -q --detach "$ref"; fi
echo "$(git rev-parse HEAD) ${ref}"
