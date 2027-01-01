#!/usr/bin/env bash
# Tests scripts/check-links.sh against fixture sites: a site whose links all resolve passes
# (page links, root-relative links, absolute kubemoot.org links, anchors, a directory link
# with an anchor, and an external link that is not fetched); a missing page, a broken
# anchor, and a broken anchor on a directory link each fail.
# The remote mode (--remote) is tested against local stub servers standing in for the preview and
# for an external site: resolving links pass, a broken internal link or anchor fails, an external
# link that answers 404 fails, one that is unreachable only warns, a missing sitemap is a run error.
#   scripts/check-links.test.sh
set -euo pipefail

here="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=scripts/test-lib.sh
. "$here/test-lib.sh"
work="$(mktemp -d)"
trap 'stop_stubs; rm -rf "$work"' EXIT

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
expect_status "a missing lychee binary fails" 2 env LYCHEE_BIN=/nonexistent "$here/check-links.sh" "$work/good"
llms="$(site llms /docs/install/)"
printf -- '- [gone](https://kubemoot.org/docs/gone/)\n' >"$llms/llms.txt"
expect_status "a broken link in llms.txt fails" 1 "$here/check-links.sh" "$llms"
# /get-kmoot has no file in the build: the site's Worker (worker/index.js) redirects it.
expect_status "links to a path the Worker redirects pass" 0 "$here/check-links.sh" "$(site redirected \
  /get-kmoot /get-kmoot/ https://kubemoot.org/get-kmoot https://kubemoot.org/get-kmoot/)"
mkdir -p "$work/empty"
expect_status "a directory without index.html fails" 2 "$here/check-links.sh" "$work/empty"

# preview NAME PAGE_HTML...: a stub "preview" whose sitemap lists /docs/ (PAGE_HTML is its body)
# with the heading anchor "top" on /docs/a/; sets preview_url.
preview() {
  local dir="$work/preview-$1"
  mkdir -p "$dir/docs/a"
  printf '<h1 id="top">a</h1>\n' >"$dir/docs/a/index.html"
  printf '<html><body>%s</body></html>\n' "$2" >"$dir/docs/index.html"
  printf '<urlset><url><loc>https://kubemoot.org/docs/</loc></url></urlset>' >"$dir/sitemap.xml"
  serve_dir "$dir" preview_url
}
mkdir -p "$work/external"
echo ok >"$work/external/index.html"
external_url=""
preview_url=""
serve_dir "$work/external" external_url
remote() { expect_status "$1" "$2" env CHECK_LINKS_DEADLINE=60 "$here/check-links.sh" --remote "$preview_url"; }

preview good "<a href=\"https://kubemoot.org/docs/a/#top\">a</a><a href=\"/docs/a/\">b</a><a href=\"${external_url}/\">e</a>"
remote "remote: resolving internal and external links pass" 0
preview bare '<a href="https://kubemoot.org">home</a><a href="https://kubemoot.org?x=1">q</a>'
expect_status "remote: a bare host in a page is read from the preview, never from kubemoot.org" 0 env HTTPS_PROXY=http://127.0.0.1:9 CHECK_LINKS_DEADLINE=60 "$here/check-links.sh" --remote "$preview_url"
preview page '<a href="https://kubemoot.org/docs/nowhere/">x</a>'
remote "remote: a missing internal page fails" 1
preview anchor '<a href="https://kubemoot.org/docs/a/#missing">x</a>'
remote "remote: a broken internal anchor fails" 1
preview gone "<a href=\"${external_url}/gone\">x</a>"
remote "remote: an external 404 fails" 1
preview flaky '<a href="http://127.0.0.1:9/down">x</a>'
remote "remote: an unreachable external link only warns" 0
expect_status "remote: a missing sitemap is a run error" 2 env CHECK_LINKS_DEADLINE=60 "$here/check-links.sh" --remote "$external_url"
expect_status "remote: a missing lychee binary fails" 2 env LYCHEE_BIN=/nonexistent "$here/check-links.sh" --remote "$preview_url"
expect_status "remote: a missing base URL is a usage error" 2 "$here/check-links.sh" --remote

# A sitemap that lists a page outside the site is a run error, not a crawl of another site.
mkdir -p "$work/foreign"
printf '<urlset><url><loc>https://other.example/page/</loc></url></urlset>' >"$work/foreign/sitemap.xml"
foreign_url=""
serve_dir "$work/foreign" foreign_url
expect_status "remote: a sitemap page outside the site is a run error" 2 env CHECK_LINKS_DEADLINE=60 "$here/check-links.sh" --remote "$foreign_url"

# An internal link that times out fails, an external one only warns.
slow_ext="$work/slow-ext"
mkdir -p "$slow_ext"
slow_ext_url=""
serve_dir "$slow_ext" slow_ext_url "$here/test-slow-server.py"
slow_internal="$work/slow-internal"
mkdir -p "$slow_internal/docs"
printf '<a href="/slow">x</a>' >"$slow_internal/docs/index.html"
printf '<urlset><url><loc>https://kubemoot.org/docs/</loc></url></urlset>' >"$slow_internal/sitemap.xml"
slow_internal_url=""
serve_dir "$slow_internal" slow_internal_url "$here/test-slow-server.py"
expect_status "remote: an internal link that times out fails" 1 env CHECK_LINKS_TIMEOUT=1 CHECK_LINKS_DEADLINE=120 "$here/check-links.sh" --remote "$slow_internal_url"
preview slowext "<a href=\"${slow_ext_url}/slow\">x</a>"
expect_status "remote: an external link that times out only warns" 0 env CHECK_LINKS_TIMEOUT=1 CHECK_LINKS_DEADLINE=120 "$here/check-links.sh" --remote "$preview_url"

# URL lists: against the build (offline) and against the live site (a stub).
urls() { printf '%s\n' "${@:2}" >"$work/$1.txt"; echo "$work/$1.txt"; }
expect_status "urls: URLs present in the build pass" 0 "$here/check-links.sh" --urls "$(urls ok \
  https://kubemoot.org/docs/install/ https://kubemoot.org/docs/install/#uninstall)" "$work/good"
expect_status "urls: a URL missing from the build fails" 1 "$here/check-links.sh" --urls "$(urls gone https://kubemoot.org/docs/introduction/install/)" "$work/good"
expect_status "urls: a missing anchor fails" 1 "$here/check-links.sh" --urls "$(urls anchor https://kubemoot.org/docs/install/#nope)" "$work/good"
: >"$work/blank.txt"
expect_status "urls: a bare host passes (it is the home page)" 0 "$here/check-links.sh" --urls "$(urls bare https://kubemoot.org)" "$work/good"
expect_status "urls: a query-only URL passes" 0 "$here/check-links.sh" --urls "$(urls query 'https://kubemoot.org?ref=docs')" "$work/good"
expect_status "urls: a fragment-only URL is checked on the home page and fails when missing" 1 "$here/check-links.sh" --urls "$(urls hostfrag 'https://kubemoot.org#nope')" "$work/good"
expect_status "urls: a line outside the site fails" 1 "$here/check-links.sh" --urls "$(urls foreign https://kubemoot.org/docs/install/ https://example.com/x)" "$work/good"
expect_status "urls: a look-alike host fails" 1 "$here/check-links.sh" --urls "$(urls alike https://kubemoot.org.example/docs/install/)" "$work/good"
expect_status "urls: duplicate lines are counted once" 0 "$here/check-links.sh" --urls "$(urls dup https://kubemoot.org/docs/install/ https://kubemoot.org/docs/install/)" "$work/good"
expect_status "urls: an empty list is a run error" 2 "$here/check-links.sh" --urls "$work/blank.txt" "$work/good"
expect_status "urls: a path the Worker redirects passes without a file in the build" 0 "$here/check-links.sh" --urls "$(urls redirect \
  https://kubemoot.org/get-kmoot https://kubemoot.org/get-kmoot/ 'https://kubemoot.org/get-kmoot?a=1')" "$work/good"
for unknown in get-kmoot-x docs/get-kmoot get-kmoot/x; do
  expect_status "urls: /$unknown only resembles a redirected path and fails" 1 "$here/check-links.sh" --urls \
    "$(urls resembles "https://kubemoot.org/$unknown")" "$work/good"
done
expect_status "live-urls: URLs the site serves pass" 0 env CHECK_LINKS_LIVE="$preview_url" CHECK_LINKS_DEADLINE=60 "$here/check-links.sh" --live-urls "$(urls liveok https://kubemoot.org/docs/a/)" 
expect_status "live-urls: a bare host goes to the site given, not to kubemoot.org" 0 env HTTPS_PROXY=http://127.0.0.1:9 CHECK_LINKS_LIVE="$preview_url" CHECK_LINKS_DEADLINE=60 "$here/check-links.sh" --live-urls "$(urls livebare https://kubemoot.org)"
expect_status "live-urls: a line outside the site fails" 1 env CHECK_LINKS_LIVE="$preview_url" "$here/check-links.sh" --live-urls "$(urls liveforeign https://example.com/x)"
expect_status "live-urls: a URL the site lacks fails" 1 env CHECK_LINKS_LIVE="$preview_url" CHECK_LINKS_DEADLINE=60 "$here/check-links.sh" --live-urls "$(urls livegone https://kubemoot.org/docs/nowhere/)"

finish
