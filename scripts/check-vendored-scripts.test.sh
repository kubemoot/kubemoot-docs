#!/usr/bin/env bash
# Tests scripts/check-vendored-scripts.sh on a fixture site: a vendored script that matches its pin and
# integrity passes; a changed file, a wrong integrity, a missing file, a page without the script and a page
# that still loads a script from a CDN each fail; a site without pages is an error.
#   scripts/check-vendored-scripts.test.sh
set -euo pipefail

here="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=scripts/test-lib.sh
. "$here/test-lib.sh"
work="$(mktemp -d)"
trap 'rm -rf "$work"' EXIT

# site NAME CONTENT [INTEGRITY]: a fixture site whose vendor/demo.min.abc.js holds CONTENT; its page loads it with
# the sha384 integrity of CONTENT unless INTEGRITY is given.
site() {
  local dir="$work/$1" content="$2" integrity="${3:-}"
  mkdir -p "$dir/vendor"
  printf '%s' "$content" >"$dir/vendor/demo.min.abc.js"
  [[ -n "$integrity" ]] || integrity="sha384-$(openssl dgst -sha384 -binary "$dir/vendor/demo.min.abc.js" | base64 -w0)"
  printf '<html><head><script src=/vendor/demo.min.abc.js integrity="%s"></script></head><body>x</body></html>\n' "$integrity" >"$dir/index.html"
  echo "$dir"
}
printf '%s' 'console.log(1)' >"$work/good.js"
sha="$(sha256sum "$work/good.js" | cut -d' ' -f1)"
printf 'demo 1.0.0 demo.min %s MIT\n' "$sha" >"$work/pins.txt"
check() { PINS="$work/pins.txt" "$here/check-vendored-scripts.sh" "$@"; }

expect_status "a script that matches its pin and integrity passes" 0 check "$(site ok 'console.log(1)')"
expect_status "a changed file fails" 1 check "$(site changed 'console.log(2)')"
expect_status "a wrong integrity fails" 1 check "$(site badsri 'console.log(1)' 'sha384-AAAA')"
mkdir -p "$work/nofile" && echo '<html><body>x</body></html>' >"$work/nofile/index.html"
expect_status "a missing file fails" 1 check "$work/nofile"
unused="$(site unused 'console.log(1)')" && echo '<html><body>x</body></html>' >"$unused/index.html"
expect_status "a page that does not load the script fails" 1 check "$unused"
cdn="$(site cdn 'console.log(1)')" && echo '<script src=https://code.jquery.com/jquery-3.7.1.min.js></script>' >>"$cdn/index.html"
expect_status "a script still loaded from a CDN fails" 1 check "$cdn"
mkdir -p "$work/empty"
expect_status "a site without pages is an error" 2 check "$work/empty"
: >"$work/nopins.txt"
expect_status "an empty pin list is an error" 2 env PINS="$work/nopins.txt" "$here/check-vendored-scripts.sh" "$work/ok"

finish
