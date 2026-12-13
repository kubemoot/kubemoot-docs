#!/usr/bin/env bash
# Tests scripts/check-headers-source.sh: the repository's own _headers and nginx.conf agree; a header that
# differs, is missing, a weak source in the policy, an image host the third-party list does not name, HSTS on
# the preview, and an add_header inside a location each fail; and on a built site an inline script, style block
# or style attribute that the policy does not cover, and an event-handler attribute, fail, while the ones the
# policy names by hash pass.
#   scripts/check-headers-source.test.sh
set -euo pipefail

here="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=scripts/test-lib.sh
. "$here/test-lib.sh"
root="$here/.."
work="$(mktemp -d)"
trap 'rm -rf "$work"' EXIT

# fixture NAME SED_HEADERS SED_NGINX: copies of the real files, changed by the two sed scripts.
fixture() {
  mkdir -p "$work/$1"
  sed -E "$2" "$root/static/_headers" >"$work/$1/_headers"
  sed -E "$3" "$root/nginx.conf" >"$work/$1/nginx.conf"
}
check() { # check NAME [PUBLIC_DIR]
  HEADERS_FILE="$work/$1/_headers" NGINX_CONF="$work/$1/nginx.conf" HOSTS_FILE="${HOSTS_FILE:-$here/third-party-hosts.txt}" "$here/check-headers-source.sh" "${@:2}"
}
# page NAME BODY: a one-page built site.
page() {
  mkdir -p "$work/site-$1"
  printf '<html><head></head><body>%s</body></html>\n' "$2" >"$work/site-$1/index.html"
  echo "$work/site-$1"
}
hash_of() { printf "'sha256-%s'" "$(printf '%s' "$1" | openssl dgst -sha256 -binary | base64 -w0)"; }

expect_status "the repository's own files agree" 0 "$here/check-headers-source.sh"
fixture same 's/^$//' 's/^$//'
expect_status "unchanged copies pass" 0 check same

fixture csp-differs "s/frame-src 'none'/frame-src 'self'/" 's/^$//'
expect_status "a policy that differs between the files fails" 1 check csp-differs
fixture no-nginx-header 's/^$//' '/X-Frame-Options/d'
expect_status "a header missing from nginx.conf fails" 1 check no-nginx-header
fixture no-live-header '/X-Content-Type-Options/d' 's/^$//'
expect_status "a header missing from _headers fails" 1 check no-live-header
fixture no-hsts '/Strict-Transport-Security/d' 's/^$//'
expect_status "no HSTS on the live site fails" 1 check no-hsts
fixture hsts-preview 's/^$//' 's/(add_header X-Frame-Options.*)/\1\n    add_header Strict-Transport-Security "max-age=31536000" always;/'
expect_status "HSTS on the preview fails" 1 check hsts-preview
fixture in-location 's/^$//' 's/(expires 30d;)/\1 add_header X-Test "1";/'
expect_status "an add_header inside a location fails" 1 check in-location

for weak in "'unsafe-eval'" "'unsafe-inline'" "'unsafe-hashes'" "https://cdn.example.net"; do
  # The same weak source in both files, so only the policy check can fail.
  fixture "weak-$weak" "s#script-src 'self'#script-src 'self' ${weak}#" "s#script-src 'self'#script-src 'self' ${weak}#"
  expect_status "the source ${weak} in script-src fails" 1 check "weak-$weak"
done
fixture wildcard "s#default-src 'self'#default-src *#" "s#default-src 'self'#default-src *#"
expect_status "a policy without default-src 'self' fails" 1 check wildcard
fixture extra-img "s#img-src 'self'#img-src 'self' https://badges.example.org#" "s#img-src 'self'#img-src 'self' https://badges.example.org#"
expect_status "an image host the third-party list does not name fails" 1 check extra-img
printf 'cdn.example.net\n' >"$work/all-kinds.txt"
expect_status "a third-party host allowed for every kind of load fails" 1 env HOSTS_FILE="$work/all-kinds.txt" HEADERS_FILE="$work/same/_headers" NGINX_CONF="$work/same/nginx.conf" "$here/check-headers-source.sh"

expect_status "a site of files only passes" 0 check same "$(page clean '<script src=/js/a.js></script><p class=x>x</p>')"
expect_status "an inline script the policy does not name fails" 1 check same "$(page script '<script>alert(1)</script>')"
expect_status "an inline style block the policy does not name fails" 1 check same "$(page block '<style>p{color:red}</style>')"
expect_status "a multi-line inline script the policy does not name fails" 1 check same "$(page mscript $'<script>\nalert(1);\nalert(2);\n</script>')"
expect_status "a multi-line inline style block the policy does not name fails" 1 check same "$(page mblock $'<style>\np{color:red}\na{color:blue}\n</style>')"
expect_status "a style attribute the policy does not name fails" 1 check same "$(page attr '<p style="color:red">x</p>')"
expect_status "an event-handler attribute fails" 1 check same "$(page handler '<a href=# onclick="go()">x</a>')"
expect_status "an empty site is an error" 2 check same "$work/empty-dir-that-is-missing"
mkdir -p "$work/nopages"
expect_status "a directory without pages is an error" 2 check same "$work/nopages"

# A script the policy names by hash passes.
inline='window.x=1'
fixture hashed "s#script-src 'self'#script-src 'self' $(hash_of "$inline")#" "s#script-src 'self'#script-src 'self' $(hash_of "$inline")#"
expect_status "an inline script named by its hash passes" 0 check hashed "$(page hashed "<script>${inline}</script>")"
expect_status "the same script under the real policy fails" 1 check same "$(page unhashed "<script>${inline}</script>")"
expect_status "an unreadable file is an error" 2 env HEADERS_FILE="$work/missing" "$here/check-headers-source.sh"

finish
