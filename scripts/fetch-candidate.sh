#!/usr/bin/env bash
# Fetches the candidate commit of a repository the release is about to publish, read-only: a
# blobless clone of a public repository (history without file contents, then only the files of the
# one commit), checked out at the newest rc tag that is an ancestor of main, at the tip of main, or
# at the newest published (final) release tag. Prints "COMMIT TAG" (TAG is "main" for the tip).
#   scripts/fetch-candidate.sh REPO_URL SPEC DEST
#     SPEC  a tag prefix such as v or docs-v: the newest PREFIX*-rc.* tag that is an ancestor of main
#           main: the tip of main
#           final:GLOB: the newest tag matching GLOB (v[0-9]*) that is not a candidate, by tag date
# Exit: 0 fetched, 1 no such tag, 2 usage or the clone failed.
set -euo pipefail

url="${1:-}"
prefix="${2:-}"
dest="${3:-}"
[[ -n "$url" && -n "$prefix" && -n "$dest" ]] || { echo "usage: fetch-candidate.sh REPO_URL TAG_PREFIX|main|final:GLOB DEST" >&2; exit 2; }
git clone -q --filter=blob:none --no-checkout "$url" "$dest" || { echo "fetch-candidate: cannot clone $url" >&2; exit 2; }
cd "$dest"
if [[ "$prefix" = main ]]; then
  ref=main
  git checkout -q --detach origin/main
elif [[ "$prefix" = final:* ]]; then
  ref="$(git tag --list "${prefix#final:}" --sort=-creatordate | grep -v -e '-rc\.' | head -n 1 || true)"
  [[ -n "$ref" ]] || { echo "fetch-candidate: no published tag matches ${prefix#final:} in $url" >&2; exit 1; }
  git checkout -q --detach "$ref"
else
  ref="$(git tag --list "${prefix}[0-9]*-rc.*" --merged origin/main | sort -V | tail -n 1)"
  [[ -n "$ref" ]] || { echo "fetch-candidate: no ${prefix}*-rc.* tag is an ancestor of main in $url" >&2; exit 1; }
  git checkout -q --detach "$ref"
fi
echo "$(git rev-parse HEAD) ${ref}"
