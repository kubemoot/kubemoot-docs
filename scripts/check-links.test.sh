#!/usr/bin/env bash
# Tests scripts/check-links.sh against fixture sites: a site whose links all resolve passes
# (page links, root-relative links, absolute kubemoot.org links, anchors, a directory link
# with an anchor, and an external link that is not fetched); a missing page, a broken
# anchor, and a broken anchor on a directory link each fail.
#   scripts/check-links.test.sh
set -euo pipefail

here="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=scripts/test-lib.sh
. "$here/test-lib.sh"
work="$(mktemp -d)"
trap 'rm -rf "$work"' EXIT

# site NAME LINK...: a two-page site; the home page holds the links, the install page has
# the heading anchor "uninstall".
site() {
  local name="$1" dir="$work/$1" link
  shift
  mkdir -p "$dir/docs/install"
  printf '<html><body><h2 id="uninstall">Uninstall</h2></body></html>\n' >"$dir/docs/install/index.html"
  {
    printf '<html><body>'
    for link in "$@"; do printf '<a href="%s">link</a>' "$link"; done
    printf '</body></html>\n'
  } >"$dir/index.html"
  echo "$dir"
}

expect_status "resolving links pass" 0 "$here/check-links.sh" "$(site good \
  /docs/install/ /docs/install/#uninstall /docs/install#uninstall https://kubemoot.org/docs/install/ \
  https://kubemoot.org/docs/install#uninstall https://example.invalid/never-fetched)"
expect_status "missing page fails" 1 "$here/check-links.sh" "$(site page /docs/install/ /docs/nowhere/)"
expect_status "broken anchor fails" 1 "$here/check-links.sh" "$(site anchor /docs/install/#no-such-heading)"
expect_status "broken anchor on a directory link fails" 1 "$here/check-links.sh" "$(site dir /docs/install#no-such-heading)"
expect_status "broken absolute link fails" 1 "$here/check-links.sh" "$(site abs https://kubemoot.org/docs/gone/)"

finish
