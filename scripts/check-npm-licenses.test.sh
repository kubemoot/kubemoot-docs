#!/usr/bin/env bash
# Tests scripts/check-npm-licenses.sh on fixture lockfiles: permissive licenses pass, an OR
# expression passes when one side is allowed, a disallowed license, an AND expression with a
# disallowed side, and a package with no license each fail, the repository's own workspace packages
# are not checked, and an unreadable lockfile is an error.
#   scripts/check-npm-licenses.test.sh
set -euo pipefail

here="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=scripts/test-lib.sh
. "$here/test-lib.sh"
work="$(mktemp -d)"
trap 'rm -rf "$work"' EXIT

# lock NAME LICENSE: a lockfile with one MIT package and one package under LICENSE (NONE: no license).
lock() {
  local license='"license": "'"$2"'",'
  [[ "$2" != NONE ]] || license=""
  printf '{"packages": {"": {"name": "site"}, "node_modules/a": {"version": "1.0.0", "license": "MIT"}, "node_modules/b": {"version": "2.0.0", %s "dev": true}}}\n' "$license" >"$work/$1.json"
  echo "$work/$1.json"
}

expect_status "permissive licenses pass" 0 "$here/check-npm-licenses.sh" "$(lock mit ISC)"
expect_status "an OR with one allowed side passes" 0 "$here/check-npm-licenses.sh" "$(lock or '(GPL-3.0-only OR MIT)')"
expect_status "a disallowed license fails" 1 "$here/check-npm-licenses.sh" "$(lock gpl GPL-3.0-only)"
expect_status "an AND with a disallowed side fails" 1 "$here/check-npm-licenses.sh" "$(lock and '(MIT AND GPL-3.0-only)')"
expect_status "a package without a license fails" 1 "$here/check-npm-licenses.sh" "$(lock none NONE)"
printf 'b@2.0.0\tfixture exception\n' >"$work/exceptions.txt"
expect_status "a package accepted by an exception passes" 0 env EXCEPTIONS="$work/exceptions.txt" "$here/check-npm-licenses.sh" "$(lock exc GPL-3.0-only)"
printf '{"packages": {"": {"name": "site"}, "node_modules/a": {"version": "1.0.0", "license": "MIT"}, "node_modules/ws": {"resolved": "packages/ws", "link": true}, "packages/ws": {"name": "ws", "version": "0.1.0"}}}\n' >"$work/workspace.json"
expect_status "the repository's own workspace package and its link are not checked" 0 "$here/check-npm-licenses.sh" "$work/workspace.json"
printf '{"packages": {"": {"name": "site"}, "node_modules/ws": {"resolved": "packages/ws", "link": true}, "node_modules/nested/node_modules/c": {"version": "3.0.0"}}}\n' >"$work/nested.json"
expect_status "an installed package without a license still fails beside a workspace link" 1 "$here/check-npm-licenses.sh" "$work/nested.json"
printf '{"packages": {"": {"name": "site"}}}\n' >"$work/empty.json"
expect_status "a lockfile without packages is an error" 2 "$here/check-npm-licenses.sh" "$work/empty.json"
printf 'not json' >"$work/broken.json"
expect_status "a lockfile jq cannot read is an error" 2 "$here/check-npm-licenses.sh" "$work/broken.json"
mkdir -p "$work/nojq"
expect_status "a missing jq is an error" 2 env PATH="$work/nojq" /bin/bash "$here/check-npm-licenses.sh" "$work/mit.json"
expect_status "an unreadable lockfile is an error" 2 "$here/check-npm-licenses.sh" "$work/nowhere.json"
expect_status "an unreadable allowlist is an error" 2 env ALLOWLIST="$work/nowhere.txt" "$here/check-npm-licenses.sh" "$work/mit.json"

finish
