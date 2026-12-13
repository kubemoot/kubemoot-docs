#!/usr/bin/env bash
# Tests scripts/resolve-preview-candidate.sh on a fixture repository with a stub gh: the newest rc
# tag that is an ancestor of the staged commit is the candidate; no such tag is an error; a failed
# candidate build of the staged commit fails at once; a running one is waited for, by state.
#   scripts/resolve-preview-candidate.test.sh
set -euo pipefail

here="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=scripts/test-lib.sh
. "$here/test-lib.sh"
work="$(mktemp -d)"
trap 'rm -rf "$work"' EXIT

repo="$work/repo"
git init -q "$repo"
commit() { git -C "$repo" -c user.name=t -c user.email=t@t commit -q --allow-empty -m "$1"; git -C "$repo" rev-parse HEAD; }
mkdir -p "$repo/.github/workflows" "$repo/content" "$repo/scripts"
cat >"$repo/.github/workflows/release-docs.yaml" <<'YAML'
on:
  push:
    branches: [main]
    paths:
      - '**.md'
      - 'content/**'
      - '!**/CLAUDE.md'
  workflow_dispatch:
YAML
git -C "$repo" add .github
a="$(commit a)"
git -C "$repo" tag docs-v0.1.0-rc.9
b="$(commit b)"
git -C "$repo" tag docs-v0.1.0-rc.10
c="$(commit c)"
git -C "$repo" checkout -q -b side "$a"
d="$(commit d)"
git -C "$repo" tag docs-v0.2.0-rc.1
git -C "$repo" checkout -q -

# gh stub: prints the runs JSON in $work/runs (one file, rewritten by the tests).
mkdir -p "$work/bin"
printf '#!/usr/bin/env bash\ncat "%s/runs"\n' "$work" >"$work/bin/gh"
chmod +x "$work/bin/gh"
runs() { printf '%s\n' "$1" >"$work/runs"; }
resolve() { env PATH="$work/bin:$PATH" WAIT_REPO="$repo" WAIT_INTERVAL=0.2 WAIT_DEADLINE=4 "$here/resolve-preview-candidate.sh" "$@"; }
printed() { resolve "$1" 2>/dev/null; }

runs '[]'
expect_status "the newest rc tag below the staged commit is the candidate (rc.10 after rc.9)" 0 test "$(printed "$c")" = "$b"
expect_status "a staged commit that is itself tagged is its own candidate" 0 test "$(printed "$b")" = "$b"
expect_status "a tag on another branch is not a candidate" 0 test "$(printed "$d")" = "$(git -C "$repo" rev-parse docs-v0.2.0-rc.1)"
git -C "$repo" tag -d docs-v0.1.0-rc.9 docs-v0.1.0-rc.10 >/dev/null
expect_status "no tag below the staged commit is an error" 1 resolve "$c"
git -C "$repo" tag docs-v0.1.0-rc.10 "$b"
runs '[{"status":"completed","conclusion":"failure"}]'
expect_status "a failed candidate build of the staged commit fails at once" 3 resolve "$c"
runs '[{"status":"completed","conclusion":"failure"},{"status":"completed","conclusion":"success"}]'
expect_status "a re-run that succeeded is a candidate" 0 resolve "$c"
runs '[{"status":"in_progress","conclusion":null}]'
expect_status "a build that never ends hits the safety deadline" 1 resolve "$c"
runs '[{"status":"in_progress","conclusion":null}]'
(sleep 1; runs '[{"status":"completed","conclusion":"success"}]') &
finisher=$!
expect_status "a running build is waited for and then resolves" 0 resolve "$c"
wait "$finisher"
# A staged commit that changed a site file has a candidate build of its own: no run yet is waited for.
echo page >"$repo/content/page.md"
git -C "$repo" add content
site="$(commit site)"
runs '[]'
expect_status "a site commit whose build has not appeared hits the safety deadline, not an older candidate" 1 resolve "$site"
(sleep 1; runs '[{"status":"in_progress","conclusion":null}]'; sleep 1; runs '[{"status":"completed","conclusion":"success"}]'; git -C "$repo" tag docs-v0.1.0-rc.11 "$site") &
appearer=$!
expect_status "a site commit's build is waited for from its appearance to its tag" 0 test "$(printed "$site")" = "$site"
wait "$appearer"
echo notes >"$repo/scripts/notes.sh"
git -C "$repo" add scripts
code="$(commit script-only)"
runs '[]'
expect_status "a commit that changed no site file is served by the earlier candidate" 0 test "$(printed "$code")" = "$site"
echo claude >"$repo/CLAUDE.md"
git -C "$repo" add CLAUDE.md
claude="$(commit claude)"
expect_status "a CLAUDE.md change is excluded and builds no candidate" 0 test "$(printed "$claude")" = "$site"
expect_status "a short commit is a usage error" 2 resolve abc123

finish
