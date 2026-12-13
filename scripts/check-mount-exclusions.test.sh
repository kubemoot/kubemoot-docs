#!/usr/bin/env bash
# Tests scripts/check-mount-exclusions.sh with fixture builds: a build without the excluded pages passes, one
# that published docs/claude/, a nested claude page or docs/readme/ fails, and a directory that is no build is an error.
#   scripts/check-mount-exclusions.test.sh
set -euo pipefail

here="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=scripts/test-lib.sh
. "$here/test-lib.sh"
work="$(mktemp -d)"
trap 'rm -rf "$work"' EXIT

# build NAME [PAGE...]: a fixture build with the given pages under docs/.
build() {
  local name="$1"
  shift
  mkdir -p "$work/$name/docs/introduction"
  echo x >"$work/$name/docs/index.html"
  local page
  for page in "$@"; do
    mkdir -p "$work/$name/docs/$page"
    echo x >"$work/$name/docs/$page/index.html"
  done
  echo "$work/$name"
}

expect_status "a build without the excluded pages passes" 0 "$here/check-mount-exclusions.sh" "$(build ok introduction/quickstart)"
expect_status "a published top-level claude page fails" 1 "$here/check-mount-exclusions.sh" "$(build top claude)"
expect_status "a published nested claude page fails" 1 "$here/check-mount-exclusions.sh" "$(build nested operating/claude)"
expect_status "a published readme page fails" 1 "$here/check-mount-exclusions.sh" "$(build readme readme)"
expect_status "a directory that is no build is an error" 2 "$here/check-mount-exclusions.sh" "$work/none"

finish
