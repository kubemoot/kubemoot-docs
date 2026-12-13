#!/usr/bin/env bash
# Tests scripts/check-lighthouse.sh against a local stub site and a real Chrome: a well-formed page
# reaches the minimum scores; a page without a title, language, viewport or alt text does not, and
# the failure names the audits that cost points; a missing jq or Chrome is a run error. Needs Chrome (CHROME_BIN or google-chrome) and the Staging tools.
#   scripts/check-lighthouse.test.sh
set -euo pipefail

here="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=scripts/test-lib.sh
. "$here/test-lib.sh"
work="$(mktemp -d)"
trap 'stop_stubs; rm -rf "$work"' EXIT
need_tool "the Staging tools (npm ci --prefix scripts/staging-tools)" test -d "$here/staging-tools/node_modules" || exit 0
chrome="${CHROME_BIN:-$(command -v google-chrome || true)}"
need_tool "Chrome (CHROME_BIN)" test -x "${chrome:-}" || exit 0

mkdir -p "$work/good" "$work/bad"
cat >"$work/good/index.html" <<'HTML'
<!DOCTYPE html>
<html lang="en"><head><meta charset="utf-8"><meta name="viewport" content="width=device-width, initial-scale=1">
<title>A well-formed page</title><meta name="description" content="A fixture page that is well formed."></head>
<body><main><h1>A well-formed page</h1><p>Plain text on a plain background.</p></main></body></html>
HTML
printf '<html><body><img src="data:image/gif;base64,R0lGODlhAQABAAAAACw="><p style="color:#ccc">x</p></body></html>\n' >"$work/bad/index.html"
site_url=""
serve_dir "$work" site_url

export CHROME_PATH="$chrome" LHCI_RUNS=1
expect_status "a well-formed page reaches the minimum scores" 0 "$here/check-lighthouse.sh" "$site_url" /good/
rc=0
"$here/check-lighthouse.sh" "$site_url" /bad/ 2>"$work/bad.err" || rc=$?
expect_status "a page without title, language and alt text falls below them" 0 test "$rc" -eq 1
expect_status "a failure names the audits that cost points" 0 grep -q "check-lighthouse: .* image-alt score 0" "$work/bad.err"
mkdir -p "$work/nojq"; ln -s "$(command -v bash)" "$work/nojq/bash"; ln -s "$(command -v dirname)" "$work/nojq/dirname"
expect_status "a missing jq is a run error" 2 env PATH="$work/nojq" bash "$here/check-lighthouse.sh" "$site_url" /good/
expect_status "a missing Chrome is a run error" 2 env CHROME_PATH=/nonexistent "$here/check-lighthouse.sh" "$site_url" /good/

finish
