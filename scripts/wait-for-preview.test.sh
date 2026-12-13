#!/usr/bin/env bash
# Tests scripts/wait-for-preview.sh against a local stub server and a fixture repository: a preview
# serving the candidate, or a descendant of it, passes; one that serves an older or unrelated commit
# keeps waiting until the deadline; a preview that takes the candidate during the wait passes (the
# wait ends on the state); a missing stamp times out, or fails at once when it is required; a
# missing argument is a usage error.
#   scripts/wait-for-preview.test.sh
set -euo pipefail

here="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=scripts/test-lib.sh
. "$here/test-lib.sh"
work="$(mktemp -d)"
trap 'stop_stubs; rm -rf "$work"' EXIT

# A history a <- b <- c, and d on its own branch from a.
repo="$work/repo"
git init -q "$repo"
commit() { git -C "$repo" -c user.name=t -c user.email=t@t commit -q --allow-empty -m "$1"; git -C "$repo" rev-parse HEAD; }
a="$(commit a)"
b="$(commit b)"
c="$(commit c)"
git -C "$repo" checkout -q -b side "$a"
d="$(commit d)"

mkdir -p "$work/site/docs"
stamp() { echo "$1" >"$work/site/docs/build-sha.txt"; }
url=""
serve_dir "$work/site" url
wait_for() { env WAIT_DEADLINE=2 WAIT_INTERVAL=0.2 WAIT_REPO="$repo" "$here/wait-for-preview.sh" "$@"; }

stamp "$b"
expect_status "a stamp equal to the candidate passes" 0 wait_for "$url" "$b"
expect_status "a stamp that descends from the candidate passes" 0 wait_for "$url" "$a"
expect_status "a stamp older than the candidate keeps waiting and times out" 1 wait_for "$url" "$c"
expect_status "a stamp on another branch times out" 1 wait_for "$url" "$d"
stamp "not-a-commit"
expect_status "a stamp that is no commit times out" 1 wait_for "$url" "$a"
rm "$work/site/docs/build-sha.txt"
expect_status "a missing stamp times out" 1 wait_for "$url" "$a"
expect_status "a missing stamp fails at once when it is required" 1 env WAIT_FAIL_IF_ABSENT=1 WAIT_DEADLINE=60 WAIT_REPO="$repo" "$here/wait-for-preview.sh" "$url" "$a"
expect_status "a preview that is down times out" 1 wait_for http://127.0.0.1:9 "$a"
expect_status "a missing commit is a usage error" 2 wait_for "$url"

# The preview takes the candidate while the wait runs: the wait ends on the state, not the clock.
stamp "$a"
(sleep 1; stamp "$c") &
changer=$!
expect_status "a preview that takes the candidate during the wait passes" 0 env WAIT_DEADLINE=30 WAIT_INTERVAL=0.2 WAIT_REPO="$repo" "$here/wait-for-preview.sh" "$url" "$b"
wait "$changer"

finish
