#!/usr/bin/env bash
# Checks the license of every npm package in the given lockfiles (package-lock.json by default)
# against the allowlist of permissive licenses (scripts/license-allowlist.txt). A package that
# declares no license, or one outside the list, fails the run and is named. The lockfile pins
# the tools, so this reads the lockfile and installs nothing.
#   scripts/check-npm-licenses.sh [LOCKFILE...]
# ALLOWLIST=file overrides the allowlist. scripts/license-exceptions.txt (EXCEPTIONS=file) names the
# packages accepted one by one, each with its reason: name@version, a tab, the reason.
# Exit: 0 all allowed, 1 a package is not, 2 jq is missing, an input cannot be read, a tool fails, or a
# lockfile holds no package (a check that read nothing proves nothing).
set -euo pipefail

command -v jq >/dev/null || { echo "check-npm-licenses: jq is required" >&2; exit 2; }
here="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=scripts/license-lib.sh
. "$here/license-lib.sh"
load_allowlist "${ALLOWLIST:-$here/license-allowlist.txt}" || exit 2
exceptions="${EXCEPTIONS:-$here/license-exceptions.txt}"
[[ $# -gt 0 ]] || set -- "$here/../package-lock.json"

is_exception() {
  local rc=0
  [[ -r "$exceptions" ]] || return 1
  grep -qF -- "$1"$'\t' "$exceptions" || rc=$?
  ((rc <= 1)) || { echo "check-npm-licenses: grep failed on $exceptions" >&2; exit 2; }
  ((rc == 0))
}

bad=0
total=0
for lock in "$@"; do
  [[ -r "$lock" ]] || { echo "check-npm-licenses: cannot read $lock" >&2; exit 2; }
  # One "name@version<TAB>license" line per package; a missing license reads NONE.
  # The repository's own workspace packages (a key outside node_modules, or its link) are this
  # repository's code, licensed by REUSE.toml; only installed packages are checked here.
  rows="$(jq -r '.packages | to_entries[] | select(.key | contains("node_modules/"))
    | select((.value.link // false) | not)
    | [(.key | sub(".*node_modules/"; "")) + "@" + (.value.version // "?"),
       ((.value.license // "NONE") | if type == "string" then . else tostring end)] | @tsv' "$lock")" \
    || { echo "check-npm-licenses: jq failed on $lock" >&2; exit 2; }
  [[ -n "$rows" ]] || { echo "check-npm-licenses: $lock holds no package" >&2; exit 2; }
  while IFS=$'\t' read -r pkg license; do
    total=$((total + 1))
    if is_exception "$pkg"; then
      continue
    elif [[ "$license" = NONE ]]; then
      echo "check-npm-licenses: ${pkg} declares no license (${lock})" >&2
      bad=$((bad + 1))
    elif ! license_allowed "$license"; then
      echo "check-npm-licenses: ${pkg} is under ${license}, which is not on the allowlist (${lock})" >&2
      bad=$((bad + 1))
    fi
  done <<<"$rows"
done
((bad == 0)) || { echo "check-npm-licenses: ${bad} package(s) not allowed" >&2; exit 1; }
echo "check-npm-licenses: ${total} package(s), every one under an allowed license"
