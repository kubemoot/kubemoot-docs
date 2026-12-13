#!/usr/bin/env bash
# Checks the security headers a served site answers with, on the home page, a docs page and the
# 404 page: a Content-Security-Policy (with a default-src or script-src and frame-ancestors),
# X-Content-Type-Options: nosniff, a Referrer-Policy, a Permissions-Policy and, over HTTPS,
# Strict-Transport-Security. Run it against the preview in Staging and against the live site daily.
#   scripts/check-headers.sh BASE_URL        (CHECK_LINKS_INSECURE=1 skips TLS verification)
# Exit: 0 all present, 1 a header is missing or weak, 2 the site could not be read.
set -euo pipefail

base="${1:?usage: check-headers.sh BASE_URL}"
base="${base%/}"
curl_args=(-sS -o /dev/null -D - --max-time 30)
[[ "${CHECK_LINKS_INSECURE:-0}" = 1 ]] && curl_args+=(-k)
failures=0

# header NAME HEADERS: the value of the header NAME, lowercased name match, empty when absent.
header() {
  awk -F': ' -v name="$1" 'tolower($1) == name { sub(/\r$/, "", $2); print $2 }' <<<"$2" | tail -n 1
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
  headers="$(curl "${curl_args[@]}" "${base}${page}")" || { echo "check-headers: cannot read ${base}${page}" >&2; exit 2; }
  need "$page" "Content-Security-Policy" "$(header content-security-policy "$headers")" "(default-src|script-src)"
  need "$page" "CSP frame-ancestors" "$(header content-security-policy "$headers")" "frame-ancestors"
  need "$page" "X-Content-Type-Options" "$(header x-content-type-options "$headers")" "^nosniff$"
  need "$page" "Referrer-Policy" "$(header referrer-policy "$headers")" "."
  need "$page" "Permissions-Policy" "$(header permissions-policy "$headers")" "."
  if [[ "$base" = https://* ]]; then
    need "$page" "Strict-Transport-Security" "$(header strict-transport-security "$headers")" "max-age=[0-9]{7,}"
  fi
}

for page in / /docs/ /no-such-page-for-the-header-check/; do check_page "$page"; done
((failures == 0)) || { echo "check-headers: ${failures} header problem(s) on ${base}" >&2; exit 1; }
echo "check-headers: the security headers are present on ${base}"
