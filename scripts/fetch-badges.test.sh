#!/usr/bin/env bash
# Tests scripts/fetch-badges.sh against a localhost stub server: a good SVG is kept with its alt
# text; a wrong content type, an oversize file, a file that is not XML or has no svg root, and an
# SVG with a script, foreignObject, event-handler attribute, external href or external url() are
# each refused with a ::warning:: and exit 0 and no file; an unreachable service writes no file; the
# alt text carries the validated score or level, or falls back to the generic text.
#   scripts/fetch-badges.test.sh
set -euo pipefail

here="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=scripts/test-lib.sh
. "$here/test-lib.sh"
work="$(mktemp -d)"
trap 'stop_stubs; rm -rf "$work"' EXIT
export BADGE_STATE_FILE="$work/state.json"
site="$work/site"
mkdir -p "$site"

svg() { printf '<svg xmlns="http://www.w3.org/2000/svg" width="20" height="20" role="img" aria-label="x">%s</svg>\n' "$1"; }
svg '<rect width="20" height="20" fill="#555"/>' >"$site/good.svg"
svg '<filter id="b"/><g filter="url(#b)"><rect width="20" height="20"/></g><use href="#b"/>' >"$site/internal.svg"
cp "$site/good.svg" "$site/wrongtype.txt"
{ printf '%s' '<svg xmlns="http://www.w3.org/2000/svg"><!--'; head -c 40000 /dev/zero | tr '\0' 'a'; printf '%s\n' '--></svg>'; } >"$site/big.svg"
svg '<script>alert(1)</script>' >"$site/script.svg"
svg '<foreignObject><p>x</p></foreignObject>' >"$site/foreign.svg"
svg '<rect width="20" height="20" onload="alert(1)"/>' >"$site/handler.svg"
svg '<a href="https://evil.example.net/"><rect width="20" height="20"/></a>' >"$site/href.svg"
svg '<rect width="20" height="20" fill="url(https://evil.example.net/p)"/>' >"$site/url.svg"
printf '<html><body>not an image</body></html>\n' >"$site/html.svg"
printf '<html xmlns="http://www.w3.org/1999/xhtml"></html>\n' >"$site/root.svg"
printf '<svg xmlns="http://www.w3.org/2000/svg"><rect></svg>\n' >"$site/broken.svg"
printf '<?xml version="1.0"?><!DOCTYPE svg [<!ENTITY a "b">]><svg xmlns="http://www.w3.org/2000/svg">&a;</svg>\n' >"$site/entity.svg"
svg '<svg:script xmlns:svg="http://www.w3.org/2000/svg">alert(1)</svg:script>' >"$site/prefixed.svg"
svg '<style>a{background:u&#114;l(http://evil.example.net/y)}</style>' >"$site/style-entity-url.svg"
svg '<style>@im&#112;ort "http://evil.example.net/x";</style>' >"$site/style-entity-import.svg"
svg '<style>a{background:url(#x)}</style>' >"$site/style-url.svg"
svg '<rect style="fill:url(http://evil.example.net/p)"/>' >"$site/style-attr.svg"
svg '<SCRIPT>alert(1)</SCRIPT>' >"$site/upper.svg"
svg '<a xmlns:xlink="http://www.w3.org/1999/xlink" xlink:href="javascript:alert(1)"><rect/></a>' >"$site/xlink.svg"
svg '<use href="http://evil.example.net/x.svg#a"/>' >"$site/use-href.svg"
svg '<x:p xmlns:x="http://www.w3.org/1999/xhtml">x</x:p>' >"$site/other-ns.svg"
svg '<set attributeName="x" to="1"/>' >"$site/not-allowed.svg"
printf '<!DOCTYPE svg [<!ENTITY e SYSTEM "file:///etc/passwd">]><svg xmlns="http://www.w3.org/2000/svg">&e;</svg>\n' >"$site/doctype-entity.svg"
printf '<!doctype svg><svg xmlns="http://www.w3.org/2000/svg"/>\n' >"$site/doctype.svg"
printf '{"score": 7.5, "note": "<script>alert(1)</script>"}' >"$site/score.json"
printf '{"score": 10}' >"$site/score10.json"
printf '{"score": 11}' >"$site/high.json"
printf '{"score": "<b>7</b>"}' >"$site/markup.json"
printf 'not json {' >"$site/bad.json"
printf '{"badge_level": "passing"}' >"$site/level.json"
printf '{"badge_level": "in_progress"}' >"$site/progress.json"
printf '{"badge_level": "platinum"}' >"$site/unknown.json"
base=''
mkdir -p "$work/pub-good/badges" "$work/pub-bad/badges"
cp "$site/good.svg" "$work/pub-good/badges/scorecard.svg"
cp "$site/good.svg" "$work/pub-good/badges/best-practices.svg"
cp "$site/script.svg" "$work/pub-bad/badges/scorecard.svg"
cp "$site/wrongtype.txt" "$work/pub-bad/badges/best-practices.txt"
serve_dir "$site" base
pub_good=''
pub_bad=''
serve_dir "$work/pub-good" pub_good
serve_dir "$work/pub-bad" pub_bad

# run SC_BADGE BP_BADGE SC_API BP_API: file names in the stub (or "none" for a missing one); output in $work/log.
run() {
  rm -rf "$work/out"
  SCORECARD_BADGE_URL="$base/$1" BESTPRACTICES_BADGE_URL="$base/$2" SCORECARD_URL="$base/$3" BESTPRACTICES_URL="$base/$4" \
    BADGE_PROTO='=http' PUBLISHED_URL="${PUBLISHED:-http://127.0.0.1:9}" "$here/fetch-badges.sh" "$work/out" >"$work/log" 2>&1
}
present() { [[ -s "$work/out/$1" ]]; }
absent() { [[ ! -e "$work/out/$1" ]]; }
logged() { grep -q -- "$1" "$work/log"; }
alt_is() { [[ "$(cat "$work/out/$1.txt")" = "$2" ]]; }

expect_status "a good badge pair exits 0" 0 run good.svg internal.svg score.json level.json
expect_status "the scorecard image is kept" 0 present scorecard.svg
expect_status "the image is the downloaded file, unchanged" 0 cmp -s "$site/good.svg" "$work/out/scorecard.svg"
expect_status "an image with internal references is kept" 0 present best-practices.svg
expect_status "no warning on success" 1 logged '::warning::'
expect_status "the scorecard alt text carries the score" 0 alt_is scorecard "OpenSSF Scorecard: 7.5"
expect_status "the best practices alt text carries the level" 0 alt_is best-practices "OpenSSF Best Practices: passing"
expect_status "the markup in a response never reaches the alt text" 1 grep -q '<' "$work/out/scorecard.txt"
run good.svg good.svg score10.json progress.json
expect_status "a whole score gets one decimal" 0 alt_is scorecard "OpenSSF Scorecard: 10.0"
expect_status "in_progress reads in progress" 0 alt_is best-practices "OpenSSF Best Practices: in progress"

for bad in high.json markup.json bad.json none.json; do
  run good.svg good.svg "$bad" unknown.json
  expect_status "the value file $bad gives the generic scorecard alt text" 0 alt_is scorecard "OpenSSF Scorecard badge"
done
expect_status "an unknown level gives the generic alt text" 0 alt_is best-practices "OpenSSF Best Practices badge"
expect_status "the image stays when only the value is bad" 0 present scorecard.svg

# Each refused image: exit 0, a warning, no file (the other badge is unaffected).
for refused in wrongtype.txt big.svg script.svg foreign.svg handler.svg href.svg url.svg html.svg root.svg broken.svg entity.svg prefixed.svg style-entity-url.svg style-entity-import.svg style-url.svg style-attr.svg upper.svg xlink.svg use-href.svg other-ns.svg not-allowed.svg doctype-entity.svg doctype.svg none.svg; do
  expect_status "$refused exits 0" 0 run "$refused" good.svg score.json level.json
  expect_status "$refused leaves no scorecard image" 0 absent scorecard.svg
  expect_status "$refused leaves no scorecard alt text" 0 absent scorecard.txt
  expect_status "$refused warns" 0 logged '::warning::fetch-badges: OpenSSF Scorecard'
  expect_status "$refused leaves the other badge" 0 present best-practices.svg
done

# The published copy is the fallback when the fresh image fails.
export PUBLISHED="$pub_good"
expect_status "a failed fresh image exits 0" 0 run script.svg none.svg score.json level.json
expect_status "the published scorecard is used" 0 cmp -s "$site/good.svg" "$work/out/scorecard.svg"
expect_status "the published badge has the generic alt text" 0 alt_is scorecard "OpenSSF Scorecard badge (value may not be current)"
expect_status "the published best practices badge is used for a missing fresh one" 0 present best-practices.svg
expect_status "the reuse warns that the value may be out of date" 0 logged 'last published badge, whose value may be out of date'
expect_status "a good fresh image still wins over the published one" 0 run good.svg good.svg score.json level.json
expect_status "a good fresh image keeps its value alt text" 0 alt_is scorecard "OpenSSF Scorecard: 7.5"
export PUBLISHED="http://127.0.0.1:9"
expect_status "fresh and published both failing exits 0" 0 run none.svg none.svg score.json level.json
expect_status "both failing leaves no image" 0 absent scorecard.svg
expect_status "both failing warns of the text link" 0 logged 'published copy is not usable'
export PUBLISHED="$pub_bad"
expect_status "a published copy that fails the checks exits 0" 0 run none.svg none.svg score.json level.json
expect_status "an unsafe published scorecard is not used" 0 absent scorecard.svg
expect_status "a published copy of the wrong type is not used" 0 absent best-practices.svg
export PUBLISHED="http://127.0.0.1:9"

# The state file tells the shortcode fresh, reused or absent for each badge.
state_is() { [[ "$(jq -r ".\"$1\"" "$BADGE_STATE_FILE")" = "$2" ]]; }
export PUBLISHED="$pub_good"
run good.svg none.svg score.json level.json
expect_status "a downloaded badge is fresh" 0 state_is scorecard fresh
expect_status "a badge from the published copy is reused" 0 state_is best-practices reused
export PUBLISHED="http://127.0.0.1:9"
run good.svg script.svg score.json level.json
expect_status "a badge that could not be had is absent" 0 state_is best-practices absent
expect_status "the state file is valid JSON for both badges" 0 jq -e 'has("scorecard") and has("best-practices")' "$BADGE_STATE_FILE"

# An unreachable service (nothing listens) exits 0 with no files and warnings.
expect_status "an unreachable service exits 0" 0 env SCORECARD_BADGE_URL=http://127.0.0.1:9/b BESTPRACTICES_BADGE_URL=http://127.0.0.1:9/b \
  SCORECARD_URL=http://127.0.0.1:9/a BESTPRACTICES_URL=http://127.0.0.1:9/a BADGE_PROTO='=http' "$here/fetch-badges.sh" "$work/down"
expect_status "an unreachable service leaves no image" 1 test -n "$(find "$work/down" -type f | head -n 1)"

# A stale image of an earlier build is removed when the service now fails.
run good.svg good.svg score.json level.json
SCORECARD_BADGE_URL="$base/script.svg" BESTPRACTICES_BADGE_URL="$base/good.svg" SCORECARD_URL="$base/score.json" BESTPRACTICES_URL="$base/level.json" \
  BADGE_PROTO='=http' "$here/fetch-badges.sh" "$work/out" >/dev/null 2>&1
expect_status "a stale image is removed" 0 absent scorecard.svg
# The default scheme is https only: a plain http badge is refused.
expect_status "plain http is refused by default" 0 env SCORECARD_BADGE_URL="$base/good.svg" "$here/fetch-badges.sh" "$work/https"
finish
