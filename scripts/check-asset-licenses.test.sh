#!/usr/bin/env bash
# Tests scripts/check-asset-licenses.sh on fixture repositories: assets with a recorded, allowed
# license pass (a directory line covers what is below it); an asset with no record, one recorded
# under a disallowed license, and a missing record file each fail.
#   scripts/check-asset-licenses.test.sh
set -euo pipefail

here="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=scripts/test-lib.sh
. "$here/test-lib.sh"
work="$(mktemp -d)"
trap 'rm -rf "$work"' EXIT

# repo NAME RECORD_LINE...: a git repository with a logo, a font and a screenshot, and a record.
repo() {
  local dir="$work/$1"
  shift
  mkdir -p "$dir/static/fonts" "$dir/content"
  : >"$dir/static/logo.svg"
  : >"$dir/static/fonts/body.woff2"
  : >"$dir/content/shot.png"
  printf '%s\n' "$@" >"$dir/assets-licenses.tsv"
  git -C "$dir" init -q
  git -C "$dir" add .
  echo "$dir"
}
tab=$'\t'

expect_status "recorded assets pass" 0 "$here/check-asset-licenses.sh" "$(repo good \
  "# comment" "static/logo.svg${tab}Apache-2.0${tab}drawn" "static/fonts/${tab}OFL-1.1${tab}upstream" "content/${tab}CC-BY-4.0${tab}captured")"
expect_status "a font without a record fails" 1 "$here/check-asset-licenses.sh" "$(repo font \
  "static/logo.svg${tab}Apache-2.0${tab}drawn" "content/${tab}Apache-2.0${tab}captured")"
expect_status "a disallowed license fails" 1 "$here/check-asset-licenses.sh" "$(repo gpl \
  "static/logo.svg${tab}GPL-3.0-only${tab}x" "static/fonts/${tab}OFL-1.1${tab}x" "content/${tab}MIT${tab}x")"
mkdir -p "$work/bare"
git -C "$work/bare" init -q
printf 'x\tMIT\tx\n' >"$work/bare/assets-licenses.tsv"
expect_status "a repository without any asset is an error" 2 "$here/check-asset-licenses.sh" "$work/bare"
expect_status "a directory that is no repository is an error" 2 "$here/check-asset-licenses.sh" "$work/nowhere-dir" "$work/bare/assets-licenses.tsv"
rm "$work/good/assets-licenses.tsv"
expect_status "a missing record file is an error" 2 "$here/check-asset-licenses.sh" "$work/good"

finish
