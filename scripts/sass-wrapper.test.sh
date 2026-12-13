#!/usr/bin/env bash
# Tests scripts/bin/sass: with the npm packages installed it speaks the embedded protocol Hugo uses,
# and without them it fails with a message naming the fix.
#   scripts/sass-wrapper.test.sh
set -euo pipefail

here="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=scripts/test-lib.sh
. "$here/test-lib.sh"
work="$(mktemp -d)"
trap 'rm -rf "$work"' EXIT

embedded() { echo | "$here/bin/sass" --embedded --version | grep -q '"compilerVersion"'; }
pinned() {
  local want got
  want="$(grep -o '"sass-embedded": "[^"]*"' "$here/../package.json" | cut -d'"' -f4)"
  got="$(echo | "$here/bin/sass" --embedded --version | grep -o '"compilerVersion": "[^"]*"' | cut -d'"' -f4)"
  [[ "$want" == "$got" ]]
}
# A copy of the wrapper in a tree without node_modules.
mkdir -p "$work/scripts/bin"
cp "$here/bin/sass" "$work/scripts/bin/sass"

if [[ -f "$here/../node_modules/sass-embedded/dist/bin/sass.js" ]]; then
  expect_status "the wrapper speaks the embedded protocol" 0 embedded
  expect_status "the compiler is the version package.json pins" 0 pinned
else
  echo "skip the embedded tests: run npm ci first"
fi
expect_status "a tree without node_modules fails with a message" 2 "$work/scripts/bin/sass" --version

finish
