#!/usr/bin/env bash
# Tests scripts/check-html.sh on fixture pages: a valid page passes; an image without alt text, a
# duplicate id and an empty directory each fail the way they should.
#   scripts/check-html.test.sh
set -euo pipefail

here="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=scripts/test-lib.sh
. "$here/test-lib.sh"
work="$(mktemp -d)"
trap 'rm -rf "$work"' EXIT
need_tool "the Staging tools (npm ci --prefix scripts/staging-tools)" test -d "$here/staging-tools/node_modules" || exit 0

# page NAME BODY: a directory with one page.
page() {
  mkdir -p "$work/$1"
  printf '<!DOCTYPE html><html lang="en"><head><meta charset="utf-8"><title>Fixture</title></head><body><main><h1>Fixture</h1>%s</main></body></html>\n' "$2" >"$work/$1/index.html"
  echo "$work/$1"
}

expect_status "a valid page passes" 0 "$here/check-html.sh" "$(page good '<img src="a.png" alt="A picture">')"
expect_status "an image without alt text fails" 1 "$here/check-html.sh" "$(page alt '<img src="a.png">')"
expect_status "a duplicate id fails" 1 "$here/check-html.sh" "$(page dup '<p id="x">a</p><p id="x">b</p>')"
mkdir -p "$work/empty"
expect_status "a directory without pages is an error" 2 "$here/check-html.sh" "$work/empty"

expect_status "a missing directory is an error" 2 "$here/check-html.sh" "$work/never-downloaded"

finish
