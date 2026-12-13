#!/usr/bin/env bash
# Tests scripts/wait-for-preview.sh against a local stub server: a preview already serving the
# wanted commit passes, one that takes it during the wait passes (the wait ends on the state),
# a stamp that never matches and a missing stamp time out, and a missing argument is a usage error.
#   scripts/wait-for-preview.test.sh
set -euo pipefail

here="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=scripts/test-lib.sh
. "$here/test-lib.sh"
work="$(mktemp -d)"
trap 'stop_stubs; rm -rf "$work"' EXIT

want=1111111111111111111111111111111111111111
other=2222222222222222222222222222222222222222
mkdir -p "$work/docs"
echo "$want" >"$work/docs/build-sha.txt"
url=""
serve_dir "$work" url
wait_for() { env WAIT_DEADLINE=3 WAIT_INTERVAL=0.2 "$here/wait-for-preview.sh" "$@"; }

expect_status "a matching stamp passes" 0 wait_for "$url" "$want"
expect_status "a stamp that never matches times out" 1 wait_for "$url" "$other"
rm "$work/docs/build-sha.txt"
expect_status "a missing stamp times out" 1 wait_for "$url" "$want"
expect_status "a preview that is down times out" 1 wait_for http://127.0.0.1:9 "$want"
expect_status "a missing commit is a usage error" 2 wait_for "$url"

# The preview takes the candidate while the wait runs: the wait ends on the state, not the clock.
(sleep 1; echo "$other" >"$work/docs/build-sha.txt") &
changer=$!
expect_status "a preview that takes the candidate during the wait passes" 0 wait_for "$url" "$other"
wait "$changer"

finish
