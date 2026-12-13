#!/usr/bin/env bash
# Tests scripts/check-headers.sh against a local stub site (test-header-server.py): all the security
# headers pass; a site without them fails and each missing header is named; a CSP without
# frame-ancestors fails; an unreachable site is a run error.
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

finish
