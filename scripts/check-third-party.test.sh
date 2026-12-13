#!/usr/bin/env bash
# Tests scripts/check-third-party.sh on fixture pages: a page that loads only from the site passes
# (links to other sites and prose naming a product are not loads); a script, an image, a stylesheet
# or an inline-style font from another host, and a tracker snippet each fail; a host on the list
# passes; a directory without pages is an error.
#   scripts/check-third-party.test.sh
set -euo pipefail

here="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=scripts/test-lib.sh
. "$here/test-lib.sh"
work="$(mktemp -d)"
trap 'rm -rf "$work"' EXIT
: >"$work/none.txt"

# page NAME BODY: a directory with one page.
page() {
  mkdir -p "$work/$1"
  printf '<html><body>%s</body></html>\n' "$2" >"$work/$1/index.html"
  echo "$work/$1"
}
check() { HOSTS="${HOSTS:-$work/none.txt}" "$here/check-third-party.sh" "$@"; }

expect_status "a page loading from the site passes" 0 check "$(page own \
  '<script src="/js/app.js"></script><img src="https://kubemoot.org/a.png"><link href="//kubemoot.org/c.css" rel=stylesheet>')"
expect_status "an outbound link and prose naming a product pass" 0 check "$(page links \
  '<a href="https://example.com/x">x</a><p>Mixpanel and google-analytics are named here.</p>')"
expect_status "a script from another host fails" 1 check "$(page script '<script src="https://cdn.example.net/x.js"></script>')"
expect_status "an image from another host fails" 1 check "$(page img '<img src=https://badges.example.org/x.svg>')"
expect_status "a stylesheet from another host fails" 1 check "$(page css '<link rel="stylesheet" href="//fonts.example.com/f.css">')"
expect_status "a font in an inline style fails" 1 check "$(page font '<style>@font-face{src:url(https://fonts.example.com/f.woff2)}</style><link rel=x href=/a>')"
expect_status "a tracker snippet fails" 1 check "$(page tracker '<script>gtag("config","G-1")</script>')"
printf 'cdn.example.net\n' >"$work/allowed.txt"
expect_status "a host on the list passes" 0 env HOSTS="$work/allowed.txt" "$here/check-third-party.sh" "$work/script"
# A host marked "img" is allowed for images only, and a "#" starts the reason.
printf 'badges.example.org img # a live badge\n' >"$work/img-only.txt"
expect_status "an image from an images-only host passes" 0 env HOSTS="$work/img-only.txt" "$here/check-third-party.sh" "$work/img"
expect_status "a script from an images-only host fails" 1 env HOSTS="$work/img-only.txt" "$here/check-third-party.sh" \
  "$(page imgscript '<script src="https://badges.example.org/x.js"></script>')"
expect_status "a stylesheet from an images-only host fails" 1 env HOSTS="$work/img-only.txt" "$here/check-third-party.sh" \
  "$(page imgcss '<link rel=stylesheet href="https://badges.example.org/x.css">')"
expect_status "an image from a host that merely contains the listed name fails" 1 env HOSTS="$work/img-only.txt" "$here/check-third-party.sh" \
  "$(page imglookalike '<img src="https://badges.example.org.evil.net/x.svg">')"
printf 'cdn.example.net # a script host with a reason\n' >"$work/reason.txt"
expect_status "a host with a reason comment passes" 0 env HOSTS="$work/reason.txt" "$here/check-third-party.sh" "$work/script"
mkdir -p "$work/empty"
expect_status "a directory without pages is an error" 2 check "$work/empty"
expect_status "a missing directory is an error" 2 check "$work/never-downloaded"

# The repository's own list is empty: the badge hosts it once allowed fail like any other host.
expect_status "the repository's host list names no host" 1 grep -qvE '^[[:space:]]*(#|$)' "$here/third-party-hosts.txt"
for badge in 'https://api.scorecard.dev/projects/github.com/kubemoot/kubemoot/badge' 'https://www.bestpractices.dev/projects/15226/badge' 'https://img.shields.io/x.svg'; do
  expect_status "an image from $badge fails against the repository's list" 1 env HOSTS="$here/third-party-hosts.txt" "$here/check-third-party.sh" \
    "$(page "own-badge-${badge//[^a-z]/}" "<img src=\"$badge\">")"
done
expect_status "a badge linked only by its page passes against the repository's list" 0 env HOSTS="$here/third-party-hosts.txt" "$here/check-third-party.sh" \
  "$(page badge-link '<a href="https://www.bestpractices.dev/projects/15226"><svg role=img aria-label="x"></svg></a>')"

finish
