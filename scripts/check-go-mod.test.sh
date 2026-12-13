#!/usr/bin/env bash
# Tests scripts/check-go-mod.sh with fixture repositories: a direct requirement passes (as a block or a one-line
# require), an indirect one, a missing one and a hugo.toml without the import fail, and a directory without the files is an error.
#   scripts/check-go-mod.test.sh
set -euo pipefail

here="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=scripts/test-lib.sh
. "$here/test-lib.sh"
work="$(mktemp -d)"
trap 'rm -rf "$work"' EXIT

# repo NAME GO_MOD_BODY [HUGO_TOML]: a fixture repository.
repo() {
  mkdir -p "$work/$1"
  printf 'module example.org/site\n\ngo 1.25.0\n\n%s\n' "$2" >"$work/$1/go.mod"
  printf '%s\n' "${3:-[[module.imports]]
  path = \"github.com/docsy/docsy/theme\"}" >"$work/$1/hugo.toml"
  echo "$work/$1"
}

expect_status "a direct one-line require passes" 0 "$here/check-go-mod.sh" "$(repo direct 'require github.com/docsy/docsy/theme v0.18.1')"
expect_status "a direct require in a block passes" 0 "$here/check-go-mod.sh" "$(repo block $'require (\n\tgithub.com/docsy/docsy/theme v0.18.1\n)')"
expect_status "an indirect require fails" 1 "$here/check-go-mod.sh" "$(repo indirect 'require github.com/docsy/docsy/theme v0.18.1 // indirect')"
expect_status "a missing require fails" 1 "$here/check-go-mod.sh" "$(repo missing 'require github.com/other/module v1.0.0')"
expect_status "a hugo.toml without the import fails" 1 "$here/check-go-mod.sh" "$(repo noimport 'require github.com/docsy/docsy/theme v0.18.1' '[params]')"
expect_status "a directory without the files is an error" 2 "$here/check-go-mod.sh" "$work/none"
expect_status "the repository itself passes" 0 "$here/check-go-mod.sh"

finish
