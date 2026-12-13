#!/usr/bin/env bash
# Tests scripts/check-a11y.sh against a local stub site and a real Chrome: an accessible page
# passes; an image without alt text and low-contrast text each fail; a skipped heading level fails; a missing page and a missing
# Chrome are run errors. Needs Chrome (CHROME_BIN or a google-chrome on the PATH) and the Staging tools.
#   scripts/check-a11y.test.sh
set -euo pipefail

here="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=scripts/test-lib.sh
. "$here/test-lib.sh"
work="$(mktemp -d)"
trap 'stop_stubs; rm -rf "$work"' EXIT
need_tool "the Staging tools (npm ci --prefix scripts/staging-tools)" test -d "$here/staging-tools/node_modules" || exit 0
CHROME_BIN="${CHROME_BIN:-$(command -v google-chrome || true)}"
need_tool "Chrome (CHROME_BIN)" test -x "${CHROME_BIN:-}" || exit 0
export CHROME_BIN

# page NAME BODY: a stub site page under /NAME/.
page() {
  mkdir -p "$work/$1"
  printf '<!DOCTYPE html><html lang="en"><head><meta charset="utf-8"><title>%s</title></head><body><main><h1>Fixture</h1>%s</main></body></html>\n' "$1" "$2" >"$work/$1/index.html"
}
page good '<img src="data:image/gif;base64,R0lGODlhAQABAAAAACw=" alt="A pixel"><p style="color:#000;background:#fff">Readable text</p>'
page noalt '<img src="data:image/gif;base64,R0lGODlhAQABAAAAACw=">'
page contrast '<p style="color:#bbb;background:#fff">Faint text</p>'
page skip '<h4>Skipped from h1 to h4</h4>'
page ordered '<h2>One level down</h2><h3>Another</h3>'
site_url=""
serve_dir "$work" site_url

expect_status "an accessible page passes" 0 "$here/check-a11y.sh" "$site_url" /good/
expect_status "an image without alt text fails" 1 "$here/check-a11y.sh" "$site_url" /noalt/
expect_status "low-contrast text fails" 1 "$here/check-a11y.sh" "$site_url" /contrast/
expect_status "a skipped heading level fails (heading-order)" 1 "$here/check-a11y.sh" "$site_url" /skip/
expect_status "headings one level at a time pass" 0 "$here/check-a11y.sh" "$site_url" /ordered/
expect_status "a missing page is a run error" 2 "$here/check-a11y.sh" "$site_url" /nowhere/
expect_status "a missing Chrome is a run error" 2 env CHROME_BIN=/nonexistent "$here/check-a11y.sh" "$site_url" /good/

finish
