#!/usr/bin/env bash
# Tests scripts/fetch-candidate.sh against a local fixture repository: the newest rc tag that is an
# ancestor of main is checked out (rc.10 after rc.9, a tag on a side branch ignored), main's tip is
# fetched on request, a prefix without a tag is an error, and an unreachable repository is a usage error.
#   scripts/fetch-candidate.test.sh
set -euo pipefail

here="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=scripts/test-lib.sh
. "$here/test-lib.sh"
work="$(mktemp -d)"
trap 'rm -rf "$work"' EXIT

src="$work/src.git"
git init -q -b main "$work/seed"
git -C "$work/seed" config uploadpack.allowFilter true
c() { echo "$1" >"$work/seed/$2"; git -C "$work/seed" add "$2"; git -C "$work/seed" -c user.name=t -c user.email=t@t commit -q -m "$1"; }
c one one.txt
git -C "$work/seed" tag v1.0.0-rc.9
c two two.txt
git -C "$work/seed" tag v1.0.0-rc.10
tagged="$(git -C "$work/seed" rev-parse HEAD)"
c three three.txt
tip="$(git -C "$work/seed" rev-parse HEAD)"
git -C "$work/seed" checkout -q -b side
c side side.txt
git -C "$work/seed" tag v9.0.0-rc.1
git -C "$work/seed" checkout -q main
tag_at() { GIT_COMMITTER_DATE="$2" git -C "$work/seed" -c user.name=t -c user.email=t@t tag -a -m "$1" "$1" "${3:-HEAD}"; }
tag_at v0.9.0 "2026-01-01T00:00:00" "$tagged"
tag_at v0.9.1 "2026-02-01T00:00:00" "$tip"
tag_at v0.8.0 "2025-01-01T00:00:00" "$tagged"
git clone -q --bare "$work/seed" "$src"
git -C "$src" config uploadpack.allowFilter true

fetch() { "$here/fetch-candidate.sh" "file://$src" "$@"; }
expect_status "the newest rc tag below main is checked out" 0 test "$(fetch v "$work/a" | cut -d' ' -f1)" = "$tagged"
expect_status "the checkout holds that commit's files and not later ones" 0 bash -c "test -f '$work/a/two.txt' && ! test -f '$work/a/three.txt'"
expect_status "a tag on a side branch is not chosen" 0 test "$(fetch v "$work/b" | cut -d' ' -f2)" = "v1.0.0-rc.10"
expect_status "main's tip is fetched on request" 0 test "$(fetch main "$work/c" | cut -d' ' -f1)" = "$tip"
expect_status "the newest published tag is chosen by date, candidates excluded" 0 test "$(fetch 'final:v[0-9]*' "$work/f" | cut -d' ' -f2)" = "v0.9.1"
expect_status "a glob without a published tag is an error" 1 fetch 'final:nothing-v[0-9]*' "$work/g"
expect_status "a prefix without a tag is an error" 1 fetch nothing-v "$work/d"
expect_status "an unreachable repository is an error" 2 "$here/fetch-candidate.sh" "file://$work/missing.git" v "$work/e"
expect_status "a missing argument is a usage error" 2 "$here/fetch-candidate.sh"

finish
