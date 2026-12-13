#!/usr/bin/env bash
# Checks the security headers where they are written, before a site serves them (scripts/check-headers.sh
# checks what a served site answers with):
#   1. static/_headers (Cloudflare, the live site) and nginx.conf (the preview and the chart) carry the same
#      Content-Security-Policy, X-Content-Type-Options, Referrer-Policy, Permissions-Policy and X-Frame-Options;
#      only the live site sends Strict-Transport-Security.
#   2. The policy is as strict as the site allows: default-src and frame-ancestors, object-src 'none', no
#      'unsafe-eval', no 'unsafe-inline', no 'unsafe-hashes', no wildcard or plain-HTTP source, and its image hosts are exactly the
#      "img" hosts of scripts/third-party-hosts.txt.
#   3. With a built site (PUBLIC_DIR): every inline script and style block has its sha256 in the policy, no
#      page has a style attribute (the policy has no 'unsafe-hashes') or an event-handler attribute. A new
#      inline script, style or style attribute fails the build here, not in a visitor's browser.
#   scripts/check-headers-source.sh [PUBLIC_DIR]    (HEADERS_FILE, NGINX_CONF and HOSTS_FILE override the files)
# Exit: 0 consistent, 1 a difference or a violation, 2 an unreadable input.
set -euo pipefail

here="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
root="$here/.."
headers_file="${HEADERS_FILE:-$root/static/_headers}"
nginx_conf="${NGINX_CONF:-$root/nginx.conf}"
hosts_file="${HOSTS_FILE:-$here/third-party-hosts.txt}"
public="${1:-}"
bad=0

fail() {
  echo "check-headers-source: $*" >&2
  bad=$((bad + 1))
}

for file in "$headers_file" "$nginx_conf" "$hosts_file"; do
  [[ -r "$file" ]] || { echo "check-headers-source: cannot read $file" >&2; exit 2; }
done

# cloudflare_value NAME: the value of the header NAME in the first block (/*) of the _headers file.
cloudflare_value() {
  awk -v name="$1" '
    /^\/\*[[:space:]]*$/ { inblock = 1; next }
    /^[^[:space:]#]/ { inblock = 0 }
    inblock && index($0, "  " name ": ") == 1 { sub("^  " name ": ", ""); print; exit }
  ' "$headers_file"
}

# nginx_value NAME: the value of the `add_header NAME "VALUE" always;` line in nginx.conf.
nginx_value() {
  sed -nE "s/^[[:space:]]*add_header ${1} \"(.*)\"( always)?;[[:space:]]*\$/\\1/p" "$nginx_conf" | head -n 1
}

check_same_values() {
  local name live preview
  for name in Content-Security-Policy X-Content-Type-Options Referrer-Policy Permissions-Policy X-Frame-Options; do
    live="$(cloudflare_value "$name")"
    preview="$(nginx_value "$name")"
    [[ -n "$live" ]] || { fail "$name is not set in $(basename "$headers_file")"; continue; }
    [[ -n "$preview" ]] || { fail "$name is not set in $(basename "$nginx_conf") (as add_header at server level)"; continue; }
    [[ "$live" = "$preview" ]] || fail "$name differs between $(basename "$headers_file") and $(basename "$nginx_conf")"
  done
  cloudflare_value Strict-Transport-Security | grep -qE 'max-age=[0-9]{7,}' || fail "Strict-Transport-Security (max-age of a year or more) is not set in $(basename "$headers_file")"
  if grep -q 'add_header Strict-Transport-Security' "$nginx_conf"; then
    fail "$(basename "$nginx_conf") sets Strict-Transport-Security; only the live site (HTTPS) sends it"
  fi
  # A location that sets its own add_header drops the server-level headers above it.
  if awk '/^[[:space:]]*location / { inloc = 1 } inloc && /add_header/ { found = 1 } END { exit !found }' "$nginx_conf"; then
    fail "$(basename "$nginx_conf") has an add_header inside a location, which drops the server-level security headers"
  fi
}

check_policy() {
  local csp="$1" token
  for token in "default-src 'self'" "frame-ancestors" "object-src 'none'" "base-uri 'self'"; do
    grep -qF "$token" <<<"$csp" || fail "the Content-Security-Policy lacks ${token}"
  done
  for token in "'unsafe-eval'" "'unsafe-inline'" "'unsafe-hashes'" ' \* ' ' http:' ' https: '; do
    ! grep -qE -- "$token" <<<"$csp " || fail "the Content-Security-Policy has a weak source: ${token}"
  done
  local script_src
  script_src="$(grep -oE "script-src [^;]*" <<<"$csp" | head -n 1)"
  grep -qE "script-src 'self'( 'sha256-[A-Za-z0-9+/=]+')*\$" <<<"$script_src" || fail "script-src is not 'self' plus sha256 hashes (got: ${script_src:-nothing})"
  check_image_hosts "$csp"
}

# check_image_hosts CSP: the https hosts of img-src are exactly the "img" hosts of the third-party list.
check_image_hosts() {
  local want have
  want="$(sed -E 's/[[:space:]]*#.*$//' "$hosts_file" | awk 'NF == 2 && $2 == "img" { print "https://" $1 }' | sort)"
  have="$(grep -oE "img-src [^;]*" <<<"$1" | grep -oE 'https?://[^ ]+' | sort || true)"
  [[ "$want" = "$have" ]] || fail "img-src hosts (${have//$'\n'/ }) are not the img hosts of $(basename "$hosts_file") (${want//$'\n'/ })"
  if sed -E 's/[[:space:]]*#.*$//' "$hosts_file" | awk 'NF == 1' | grep -q .; then
    fail "$(basename "$hosts_file") lists a host for every kind of load; the policy allows images only"
  fi
}

# sha256_token DATA: the CSP hash source of DATA, 'sha256-BASE64'.
sha256_token() {
  printf "'sha256-%s'" "$(printf '%s' "$1" | openssl dgst -sha256 -binary | base64 -w0)"
}

# directive_of CSP NAME: the source list of the directive NAME, or of default-src when it has none.
directive_of() {
  local list
  list="$(grep -oE "(^|; )$2 [^;]*" <<<"$1" | head -n 1 || true)"
  [[ -n "$list" ]] || list="$(grep -oE "default-src [^;]*" <<<"$1" | head -n 1)"
  echo "$list"
}

# covered CSP DIRECTIVE DATA WHAT FILE: fails unless the hash of DATA is in the directive.
covered() {
  local token
  token="$(sha256_token "$3")"
  grep -qF -- "$token" <<<"$(directive_of "$1" "$2")" || fail "$5: $4 is not covered by $2 (add $token): ${3:0:80}"
}

check_pages() {
  local csp="$1" page data
  [[ -n "$(find "$public" -name '*.html' -print -quit)" ]] || { echo "check-headers-source: no HTML pages in $public" >&2; exit 2; }
  while IFS= read -r -d '' page; do
    while IFS= read -r -d '' data; do
      [[ -z "${data//[[:space:]]/}" ]] || covered "$csp" script-src "$data" "an inline script" "${page#"$public"/}"
    done < <(grep -Pzo '(?s)<script(?![^>]*\bsrc=)[^>]*>\K.*?(?=</script>)' "$page" || true)
    while IFS= read -r -d '' data; do
      [[ -z "${data//[[:space:]]/}" ]] || covered "$csp" style-src "$data" "an inline style block" "${page#"$public"/}"
    done < <(grep -Pzo '(?s)<style[^>]*>\K.*?(?=</style>)' "$page" || true)
    while IFS= read -r data; do
      covered "$csp" style-src-attr "$data" "a style attribute" "${page#"$public"/}"
    done < <(grep -oE '<[a-zA-Z][^>]* style=("[^"]*"|[^ >]*)' "$page" | sed -E 's/.* style=//; s/^"//; s/"$//' | sort -u)
    if grep -qE '<[a-zA-Z][^>]* on[a-z]+=' "$page"; then
      fail "${page#"$public"/}: an event-handler attribute (onclick and the like) cannot run under the policy; use a script file"
    fi
  done < <(find "$public" -name '*.html' -print0)
}

main() {
  local csp
  check_same_values
  csp="$(cloudflare_value Content-Security-Policy)"
  [[ -z "$csp" ]] || check_policy "$csp"
  [[ -z "$public" || -z "$csp" ]] || check_pages "$csp"
  ((bad == 0)) || exit 1
  echo "check-headers-source: $(basename "$headers_file") and $(basename "$nginx_conf") agree${public:+, and the pages of $public fit the policy}"
}

main
