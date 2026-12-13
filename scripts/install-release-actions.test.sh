#!/usr/bin/env bash
# Tests scripts/install-release-actions.sh against a local repository: the pinned commit is
# fetched and checked out; a second run changes nothing; a directory at another commit is
# replaced; a commit the repository does not hold fails. Nothing reaches the network.
#   scripts/install-release-actions.test.sh
set -euo pipefail

here="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=scripts/test-lib.sh
. "$here/test-lib.sh"
# shellcheck source=tapes/tool-versions
. "$here/../tapes/tool-versions"
work="$(mktemp -d)"
trap 'rm -rf "$work"' EXIT

# A stand-in repository with one commit, pinned by the copy of the script below.
src="$work/src"
git init -q "$src"
echo shared >"$src/public-safety.sh"
git -C "$src" add public-safety.sh
git -C "$src" -c user.name=t -c user.email=t@example.org commit -q -m one
commit="$(git -C "$src" rev-parse HEAD)"
git -C "$src" config uploadpack.allowAnySHA1InWant true

# The script reads its pin from tapes/tool-versions; the test runs a copy beside a pin of its own.
mkdir -p "$work/site/scripts" "$work/site/tapes"
cp "$here/install-release-actions.sh" "$work/site/scripts/"
printf 'RELEASE_ACTIONS_COMMIT=%s\n' "$commit" >"$work/site/tapes/tool-versions"
run=("$work/site/scripts/install-release-actions.sh")

export RELEASE_ACTIONS_REPO="file://$src"
expect_status "the pinned commit installs" 0 "${run[@]}" "$work/out"
expect_status "the checkout is the pinned commit" 0 test "$(git -C "$work/out" rev-parse HEAD)" = "$commit"
expect_status "the shared file is there" 0 test -f "$work/out/public-safety.sh"
expect_status "a second run leaves it alone" 0 "${run[@]}" "$work/out"
echo stray >"$work/out/stray"
expect_status "a run at the pinned commit keeps the directory" 0 test -f "$work/out/stray"
git -C "$work/out" -c user.name=t -c user.email=t@example.org commit -q --allow-empty -m other
expect_status "a directory at another commit is replaced" 0 "${run[@]}" "$work/out"
expect_status "the replaced directory is at the pinned commit" 0 test "$(git -C "$work/out" rev-parse HEAD)" = "$commit"
printf 'RELEASE_ACTIONS_COMMIT=%s\n' "$(printf 'a%.0s' {1..40})" >"$work/site/tapes/tool-versions"
expect_status "a commit the repository does not hold fails" 128 "${run[@]}" "$work/out2"

finish
