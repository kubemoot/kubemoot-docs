#!/usr/bin/env bash
# Renders layouts/shortcodes/badge.html with Hugo in a throwaway site: a fresh badge is an image
# link to its live page with no asterisk and no title; a reused badge carries the asterisk (hidden
# from assistive technology, its alt text says the value may not be current) and the title; an
# absent badge is a plain text link; a missing state file renders the same as fresh; a malformed one
# renders text links and does not fail the build.
#   scripts/badge-render.test.sh
set -euo pipefail

here="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=scripts/test-lib.sh
. "$here/test-lib.sh"
need_tool hugo hugo version || exit 0
work="$(mktemp -d)"
trap 'rm -rf "$work"' EXIT

# render STATE_JSON ALT_SC: builds the site and leaves the page in $work/public/index.html.
render() {
  local site="$work/site"
  rm -rf "$site" "$work/public"
  mkdir -p "$site/layouts/shortcodes" "$site/content" "$site/assets/badges"
  cp "$here/../layouts/shortcodes/badge.html" "$site/layouts/shortcodes/"
  printf '<html><body>{{ .Content }}</body></html>\n' >"$site/layouts/index.html"
  printf -- '---\ntitle: t\n---\n{{< badge name="scorecard" label="OpenSSF Scorecard" >}}\n{{< badge name="best-practices" label="OpenSSF Best Practices" >}}\n' >"$site/content/_index.md"
  printf '<svg xmlns="http://www.w3.org/2000/svg" width="1" height="1"/>' >"$site/assets/badges/scorecard.svg"
  printf '%s' "$2" >"$site/assets/badges/scorecard.txt"
  [[ -z "$1" ]] || printf '%s' "$1" >"$site/assets/badges/state.json"
  printf 'baseURL = "https://example.org/"\ndisableKinds = ["taxonomy","term","RSS","sitemap","section"]\n' >"$site/hugo.toml"
  hugo --source "$site" --destination "$work/public" --quiet
}
page() { cat "$work/public/index.html"; }
has() { page | grep -q -- "$1"; }

fresh_alt='OpenSSF Scorecard: 7.5'
reused_alt='OpenSSF Scorecard badge (value may not be current)'
title='title="This value may not be current: the latest result could not be read at build time."'

expect_status "a fresh badge renders" 0 render '{"scorecard":"fresh","best-practices":"absent"}' "$fresh_alt"
expect_status "a fresh badge is an image link to the live page" 0 has 'href="https://scorecard.dev/viewer/?uri=github.com/kubemoot/kubemoot"><img'
expect_status "a fresh badge has the value in its alt text" 0 has "alt=\"$fresh_alt\""
expect_status "a fresh badge has no asterisk" 1 has 'kubemoot-badge-stale'
expect_status "a fresh badge has no title" 1 has 'title='
expect_status "an absent badge is a text link" 0 has '>OpenSSF Best Practices</a>'

expect_status "a reused badge renders" 0 render '{"scorecard":"reused","best-practices":"absent"}' "$reused_alt"
expect_status "a reused badge carries the asterisk in the link" 0 has 'kubemoot-badge-stale" aria-hidden="true">\*</span></a>'
expect_status "a reused badge carries the title" 0 has "$title"
expect_status "a reused badge says in its alt text that the value may not be current" 0 has "alt=\"$reused_alt\""

expect_status "a malformed state file does not fail the build" 0 render '{"scorecard": ' "$fresh_alt"
expect_status "a malformed state file falls back to a text link" 0 has '>OpenSSF Scorecard</a>'
expect_status "a malformed state file shows no image" 1 has '<img'
expect_status "no state file renders a fresh badge" 0 render '' "$fresh_alt"
expect_status "no state file shows no asterisk" 1 has 'kubemoot-badge-stale'
finish
