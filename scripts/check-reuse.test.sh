#!/usr/bin/env bash
# Tests scripts/check-reuse.sh on fixture repositories: a compliant one passes, one with a file
# that declares no license fails, and a missing reuse binary is a run error.
#   scripts/check-reuse.test.sh
set -euo pipefail

here="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=scripts/test-lib.sh
. "$here/test-lib.sh"
work="$(mktemp -d)"
trap 'rm -rf "$work"' EXIT

# fixture NAME: a repository whose files are all Apache-2.0 through REUSE.toml.
fixture() {
  local dir="$work/$1"
  mkdir -p "$dir/LICENSES"
  cp "$here/../LICENSES/Apache-2.0.txt" "$dir/LICENSES/"
  printf 'version = 1\n\n[[annotations]]\npath = "**.md"\nSPDX-FileCopyrightText = "2026 The Kubemoot Authors"\nSPDX-License-Identifier = "Apache-2.0"\n' >"$dir/REUSE.toml"
  echo "page" >"$dir/page.md"
  echo "$dir"
}

expect_status "a compliant repository passes" 0 "$here/check-reuse.sh" "$(fixture good)"
unlicensed="$(fixture bad)"
echo "no license declared here" >"$unlicensed/script.sh"
expect_status "a file without a declared license fails" 1 "$here/check-reuse.sh" "$unlicensed"
expect_status "a missing reuse binary fails" 2 env REUSE_BIN=/nonexistent "$here/check-reuse.sh" "$work/good"

finish
