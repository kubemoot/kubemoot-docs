#!/usr/bin/env bash
# Tests select-pages.sh against fixture repositories: the last FINAL docs release tag is the base (a
# candidate never is), a changed page and an added page are selected, a page renamed with changes is
# selected and one renamed without changes is not, a deleted page is reported and not read, no changed
# page gives an empty selection, a file that is no page and the repository's own README are ignored,
# no final tag selects every page, a tag that records no kubemoot commit and a clone that lacks it are
# said in a note, and the component docs follow the kubemoot commits the tags record.
#   scripts/docs-review/select-pages.test.sh
set -euo pipefail

here="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=scripts/test-lib.sh
. "$here/../test-lib.sh"
work="$(mktemp -d)"
trap 'rm -rf "$work"' EXIT
select_pages="$here/select-pages.sh"

g() { git -C "$repo" -c user.name=t -c user.email=t@t "$@"; }
put() { mkdir -p "$(dirname "$repo/$1")"; printf '%s\n' "$2" >"$repo/$1"; }
commit() { g add -A && g commit -q -m "$1"; }
# new_repo NAME: an empty repository in $repo.
new_repo() { repo="$work/$1"; git init -q "$repo"; }
# tag_with NAME KUBEMOOT_SHA: an annotated docs tag whose message records the kubemoot commit.
tag_with() { g tag -a "$1" -m "Release $1" -m "Built with kubemoot docs @ $2"; }
sha40() { printf '%040d' "$1"; }
run() { "$select_pages" --repo "$repo" "$@" 2>&1; }
kinds() { run "$@" | awk -F'\t' '$1 != "note" {print $1 " " $2}' | sort; }

# The base: two pages, a section index, a page to rename, a page to delete, a README.
new_repo base
put content/en/_index.md "home"
put content/en/a.md "a"
put content/en/guide/_index.md "guide"
put content/en/guide/old-name.md "a long page that stays the same when it moves, with enough text to be one"
put content/en/gone.md "gone"
put content/en/README.md "not a page"
commit base
tag_with docs-v1.0.0 "$(sha40 1)"
put content/en/c.md "an candidate-era page"
commit candidate-work
tag_with docs-v1.1.0-rc.1 "$(sha40 2)"

# Changes after the final tag.
put content/en/a.md "a, changed"
put content/en/new/page.md "new"
put content/en/photo.png "binary"
put content/en/README.md "changed readme"
g mv content/en/guide/old-name.md content/en/guide/new-name.md
g rm -q content/en/gone.md
commit changes
want="$(printf '%s\n' 'deleted /gone/' 'review /a/' 'review /c/' 'review /new/page/' 'unchanged /guide/new-name/' | sort)"
expect_status "changed, added, renamed-only and deleted pages are sorted into kinds" 0 test "$(kinds)" = "$want"
expect_status "the candidate tag is not the base, so a page added in its window is selected" 0 grep -q 'review	/c/	' <(run)
expect_status "a file that is no page and the README are ignored" 1 grep -q 'photo\|README' <(run)
expect_status "the note names the final tag as the base" 0 grep -q 'since docs-v1.0.0$' <(run)

# A rename with edits is reviewed under its new name.
g mv content/en/guide/new-name.md content/en/guide/renamed.md
put content/en/guide/renamed.md "a long page that stays the same when it moves, with enough text to be one, and one new sentence"
commit rename-with-edit
expect_status "a page renamed with changes is selected under its new name" 0 grep -q 'review	/guide/renamed/	' <(run)

# Nothing changed since the final tag.
new_repo none
put content/en/a.md "a"
commit base
tag_with docs-v1.0.0 "$(sha40 1)"
put README.md "outside content"
commit outside
expect_status "no changed page gives no review line" 1 grep -q '^review' <(run)
expect_status "no changed page still exits 0" 0 run

# No final tag: every page, said in a note; a candidate alone is not a base.
new_repo notag
put content/en/a.md "a"
put content/en/b/_index.md "b"
commit base
tag_with docs-v0.1.0-rc.3 "$(sha40 1)"
expect_status "no final tag selects every page" 0 test "$(kinds)" = "$(printf '%s\n' 'review /a/' 'review /b/')"
expect_status "no final tag is said in a note" 0 grep -q 'no final docs release tag' <(run)
new_repo untagged
put content/en/a.md "a"
commit base
expect_status "a repository with no tag at all selects every page" 0 test "$(kinds)" = "review /a/"

# The root section index is the root address.
new_repo root
put content/en/_index.md "home"
commit base
expect_status "the root index is /" 0 test "$(kinds)" = "review /"

# Component docs: the kubemoot commits the tags record.
kube="$work/kubemoot"
git init -q "$kube"
kg() { git -C "$kube" -c user.name=t -c user.email=t@t "$@"; }
mkdir -p "$kube/docs/concepts" "$kube/docs/introduction"
printf 'x\n' >"$kube/docs/concepts/old.md"
printf 'x\n' >"$kube/docs/README.md"
printf 'x\n' >"$kube/docs/introduction/faq.md"
kg add -A && kg commit -q -m k1
k1="$(kg rev-parse HEAD)"
printf 'changed\n' >"$kube/docs/concepts/old.md"
printf 'new\n' >"$kube/docs/concepts/fresh.md"
printf 'changed\n' >"$kube/docs/README.md"
printf 'changed\n' >"$kube/docs/introduction/faq.md"
kg add -A && kg commit -q -m k2
k2="$(kg rev-parse HEAD)"

new_repo component
put content/en/a.md "a"
commit base
tag_with docs-v1.0.0 "$k1"
put content/en/a.md "a, changed"
commit next
tag_with docs-v1.1.0-rc.1 "$k2"
cand="$(g rev-parse HEAD)"
expect_status "component pages changed between the tags' kubemoot commits are selected" 0 test "$(kinds --candidate "$cand" --component-repo "$kube")" = "$(printf '%s\n' 'review /a/' 'review /docs/concepts/fresh/' 'review /docs/concepts/old/')"
expect_status "a component README and a site-owned page are no pages" 1 grep -q 'README\|faq' <(run --candidate "$cand" --component-repo "$kube")
expect_status "with no component clone only the site is read" 0 test "$(kinds --candidate "$cand")" = "review /a/"
expect_status "a candidate with no tag is said in a note" 0 grep -q 'component docs not read' <(run --candidate "$(sha40 9)" --component-repo "$kube")
expect_status "a kubemoot commit the clone lacks is said in a note" 0 grep -q 'component docs not read' <(run --candidate "$cand" --component-repo "$work/none")

new_repo missing-from
put content/en/a.md "a"
commit base
tag_with docs-v1.0.0 "$(sha40 7)"
put content/en/a.md "a, changed"
commit next
tag_with docs-v1.1.0-rc.1 "$k2"
expect_status "a final tag whose kubemoot commit the clone lacks reads every component page" 0 grep -q 'review	/docs/concepts/old/	' <(run --candidate "$(g rev-parse HEAD)" --component-repo "$kube")
expect_status "an unknown option is a usage error" 2 "$select_pages" --nonsense

finish
