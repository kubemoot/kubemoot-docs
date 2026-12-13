#!/usr/bin/env bash
# Checks the security headers a served site answers with, on the home page, a docs page and the
# 404 page: a Content-Security-Policy (with a default-src or script-src and frame-ancestors),
# X-Content-Type-Options: nosniff, a Referrer-Policy and a Permissions-Policy. Run it against the
# preview in Staging and against the live site daily. Strict-Transport-Security is required on the
# live site only (https://kubemoot.org, where Cloudflare sends it): the homelab Gateway sets no HSTS
# header, and the preview is a LAN site; REQUIRE_HSTS=1 or 0 overrides.
#   scripts/check-headers.sh BASE_URL        (CHECK_LINKS_INSECURE=1 skips TLS verification;
#                                             SITE_LABEL names the site in messages)
# Exit: 0 all present, 1 a header is missing or weak, 2 the site could not be read.
set -euo pipefail

here="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=scripts/sitemap-lib.sh
. "$here/sitemap-lib.sh"
base="${1:?usage: check-headers.sh BASE_URL}"
base="${base%/}"
label="$(site_label "$base")"
require_hsts="${REQUIRE_HSTS:-}"
[[ -n "$require_hsts" ]] || { [[ "$base" = https://kubemoot.org ]] && require_hsts=1 || require_hsts=0; }
failures=0

# header NAME HEADERS: the value of the header NAME, lowercased name match, empty when absent.
header() {
  # The value is everything after the first ": " (a policy such as "img-src data: https://x" holds more of them).
  awk -v name="$1" '{ sep = index($0, ": ") } sep > 0 && tolower(substr($0, 1, sep - 1)) == name { value = substr($0, sep + 2); sub(/\r$/, "", value); print value }' <<<"$2" | tail -n 1
}

# need PAGE LABEL VALUE PATTERN: fails the check when VALUE does not match the extended regex PATTERN.
need() {
  if ! grep -qiE -- "$4" <<<"$3"; then
    echo "check-headers: ${1}: ${2} is missing or weak (got: ${3:-nothing})" >&2
    failures=$((failures + 1))
  fi
}

check_page() {
  local page="$1" headers
  headers="$(SITE_CURL_NOFAIL=1 site_curl --max-time 30 -o /dev/null -D - "${base}${page}")" || { echo "check-headers: cannot read ${page} on ${label}" >&2; exit 2; }
  need "$page" "Content-Security-Policy" "$(header content-security-policy "$headers")" "(default-src|script-src)"
  need "$page" "CSP frame-ancestors" "$(header content-security-policy "$headers")" "frame-ancestors"
  need "$page" "X-Content-Type-Options" "$(header x-content-type-options "$headers")" "^nosniff$"
  need "$page" "Referrer-Policy" "$(header referrer-policy "$headers")" "."
  need "$page" "Permissions-Policy" "$(header permissions-policy "$headers")" "."
  if [[ "$require_hsts" = 1 ]]; then
    need "$page" "Strict-Transport-Security" "$(header strict-transport-security "$headers")" "max-age=[0-9]{7,}"
  fi
}

for page in / /docs/ /no-such-page-for-the-header-check/; do check_page "$page"; done
((failures == 0)) || { echo "check-headers: ${failures} header problem(s) on ${label}" >&2; exit 1; }
echo "check-headers: the security headers are present on ${label}"
