#!/usr/bin/env bash
# Tests scripts/check-headers.sh against a local stub site (test-header-server.py): all the security
# headers pass; a site without them fails and each missing header is named; a CSP without
# frame-ancestors fails; an unreachable site is a run error; the HTTP to HTTPS redirect (required on the
# live site, switched on here with REQUIRE_REDIRECT) passes on a 301 or 308 to the https address and fails on
# another status, another target, no Location or a plain page.
#   scripts/check-headers.test.sh
set -euo pipefail

here="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=scripts/test-lib.sh
. "$here/test-lib.sh"
work="$(mktemp -d)"
trap 'stop_stubs; rm -rf "$work"' EXIT
echo "page" >"$work/index.html"

full_url="" none_url="" weak_url=""
HEADER_MODE=full serve_dir "$work" full_url "$here/test-header-server.py"
HEADER_MODE=none serve_dir "$work" none_url "$here/test-header-server.py"
HEADER_MODE=nocsp-frame serve_dir "$work" weak_url "$here/test-header-server.py"

expect_status "a site with the security headers passes" 0 "$here/check-headers.sh" "$full_url"
expect_status "a site without them fails" 1 "$here/check-headers.sh" "$none_url"
named="$("$here/check-headers.sh" "$none_url" 2>&1 || true)"
for header in Content-Security-Policy X-Content-Type-Options Referrer-Policy Permissions-Policy; do
  expect_status "a missing ${header} is named" 0 grep -q "${header}" <<<"$named"
done
expect_status "a CSP without frame-ancestors fails" 1 "$here/check-headers.sh" "$weak_url"
expect_status "HSTS is required when asked for" 1 env REQUIRE_HSTS=1 "$here/check-headers.sh" "$full_url"
expect_status "HSTS is not required of the preview by default" 0 env REQUIRE_HSTS=0 "$here/check-headers.sh" "$full_url"
expect_status "an unreachable site is a run error" 2 "$here/check-headers.sh" http://127.0.0.1:9

# The redirect: the stub for the HTTP address answers as the live site's does; the site under test
# is full_url, so the https address expected is full_url with https.
https_url="https://${full_url#*://}/"
redirect_check() {
  env REQUIRE_REDIRECT=1 REDIRECT_HTTP_URL="$1" "$here/check-headers.sh" "$full_url"
}
r301="" r308="" r302="" rwrong="" rnoloc=""
REDIRECT_STATUS=301 REDIRECT_TO="$https_url" serve_dir "$work" r301 "$here/test-header-server.py"
REDIRECT_STATUS=308 REDIRECT_TO="$https_url" serve_dir "$work" r308 "$here/test-header-server.py"
REDIRECT_STATUS=302 REDIRECT_TO="$https_url" serve_dir "$work" r302 "$here/test-header-server.py"
REDIRECT_STATUS=301 REDIRECT_TO="http://example.invalid/" serve_dir "$work" rwrong "$here/test-header-server.py"
REDIRECT_STATUS=301 serve_dir "$work" rnoloc "$here/test-header-server.py"
expect_status "a 301 to the https address passes" 0 redirect_check "$r301"
expect_status "a 308 to the https address passes" 0 redirect_check "$r308"
expect_status "a 302 fails" 1 redirect_check "$r302"
expect_status "a 301 to another address fails" 1 redirect_check "$rwrong"
expect_status "a 301 without a Location fails" 1 redirect_check "$rnoloc"
expect_status "a plain page on the HTTP address fails" 1 redirect_check "$full_url"
expect_status "the failure names the status" 0 grep -q "answers 302" <<<"$(redirect_check "$r302" 2>&1 || true)"
expect_status "an unreachable HTTP address is a run error" 2 redirect_check "http://127.0.0.1:9"
expect_status "the redirect is not required of the preview by default" 0 env -u REQUIRE_REDIRECT "$here/check-headers.sh" "$full_url"

finish
