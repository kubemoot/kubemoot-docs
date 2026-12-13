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
# A stub lhci that writes a report per URL, ending on the base URL or on another site.
mkdir -p "$work/stub"
cat >"$work/stub/lhci" <<'STUB'
#!/usr/bin/env bash
[[ "$1" == collect ]] || exit 0
mkdir -p .lighthouseci
final="${STUB_FINAL:-}"
audits='{}'; [[ -z "${STUB_AUDIT:-}" ]] || audits="{\"$STUB_AUDIT\": {\"score\": 0}}"
for a in "$@"; do case "$a" in --config=*) [[ -z "${STUB_CONFIG:-}" ]] || cp "${a#--config=}" "$STUB_CONFIG" ;; esac; done
for a in "$@"; do
  case "$a" in --collect.url=*) url="${a#--collect.url=}"; [[ -z "${STUB_URLS:-}" ]] || echo "$url" >>"$STUB_URLS"; [[ -z "${STUB_NOREPORT:-}" ]] || continue; printf '{"requestedUrl":"%s","finalDisplayedUrl":"%s","audits":%s}\n' "$url" "${final:-$url}" "$audits" >".lighthouseci/lhr-$RANDOM.json" ;; esac
done
STUB
chmod +x "$work/stub/lhci"
stub() { env LHCI_BIN="$work/stub/lhci" CHROME_PATH=/bin/true "$@" "$here/check-lighthouse.sh" http://preview.test /docs/ /; }
base_stub() { env LHCI_BIN="$work/stub/lhci" CHROME_PATH=/bin/true "${@:2}" "$here/check-lighthouse.sh" "$1" /; }
expect_status "pages that end on the base URL are measured" 0 stub
expect_status "a report holding a skipped audit is a run error" 2 stub STUB_AUDIT=is-on-https
printf '{"ci":{"collect":{"settings":{"skipAudits":"is-on-https"}}}}\n' >"$work/badskip.json"
expect_status "a skipAudits that is not a list is a run error" 2 stub LHCI_CONFIG="$work/badskip.json"
expect_status "an audit that is not skipped is fine in a report" 0 stub STUB_AUDIT=image-alt
stub STUB_CONFIG="$work/used.json" >/dev/null 2>&1 || true
expect_status "the config lhci reads keeps skipAudits" 0 jq -e '.ci.collect.settings.skipAudits | index("is-on-https") and index("redirects-http")' "$work/used.json"
expect_status "the config lhci reads carries Chrome's flags" 0 jq -e '.ci.collect.settings.chromeFlags | contains("--disable-dev-shm-usage")' "$work/used.json"
expect_status "a page that redirects to another site is a run error" 2 stub STUB_FINAL=https://live.example.org/docs/
expect_status "a page that redirects outside the base path is a run error" 2 stub STUB_FINAL=http://preview.test.evil.example/docs/
expect_status "a scheme flip to https is a run error" 2 base_stub http://preview.test STUB_FINAL=https://preview.test/
expect_status "a base with a default port matches a final URL without it" 0 base_stub http://preview.test:80 STUB_FINAL=http://preview.test/
expect_status "a https base with its default port matches" 0 base_stub https://preview.test:443 STUB_FINAL=https://preview.test/
expect_status "a different port is a run error" 2 base_stub http://preview.test:8080 STUB_FINAL=http://preview.test/
expect_status "a run that leaves no report is a run error" 2 stub STUB_NOREPORT=1
env LHCI_BIN="$work/stub/lhci" CHROME_PATH=/bin/true STUB_URLS="$work/urls" "$here/check-lighthouse.sh" http://preview.test >/dev/null 2>&1 || true
expect_status "with no paths the default pages are the home, the docs and the install page" 0 test "$(tr '\n' ' ' <"$work/urls")" = "http://preview.test/ http://preview.test/docs/ http://preview.test/docs/introduction/install/ "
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
