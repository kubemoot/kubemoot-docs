#!/usr/bin/env bash
# Checks that every image and font the repository tracks has its license recorded: a line in the
# record (assets-licenses.tsv: PATH, SPDX license, source, tab-separated; a PATH ending in / covers
# the files below it) and that the recorded license is on the allowlist. The brand files copied
# from github.com/kubemoot/.github (brand.lock) are recorded there too. Fonts that Hugo modules
# bring into the build are not tracked here; their licenses are those of the module (Docsy).
#   scripts/check-asset-licenses.sh [REPO_DIR] [RECORD]     (ALLOWLIST=file overrides the allowlist)
# Exit: 0 all recorded and allowed, 1 a gap, 2 unreadable input, a failed git or grep, or no asset at all
# (a check that read nothing proves nothing).
set -euo pipefail

here="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=scripts/license-lib.sh
. "$here/license-lib.sh"
load_allowlist "${ALLOWLIST:-$here/license-allowlist.txt}" || exit 2
repo="${1:-$here/..}"
record="${2:-$repo/assets-licenses.tsv}"
[[ -r "$record" ]] || { echo "check-asset-licenses: cannot read the record $record" >&2; exit 2; }
extensions='png|jpe?g|gif|webp|avif|svg|ico|woff2?|ttf|otf|eot'

# recorded_license FILE: the license of the first record line that names FILE or a directory above it.
recorded_license() {
  local path license _
  while IFS=$'\t' read -r path license _; do
    case "$path" in '#'* | '') continue ;; esac
    if [[ "$1" = "$path" || ( "$path" = */ && "$1" = "$path"* ) ]]; then
      echo "$license"
      return 0
    fi
  done <"$record"
  return 1
}

bad=0
checked=0
list="$(mktemp)"
trap 'rm -f "$list"' EXIT
git -C "$repo" ls-files -z >"$list" || { echo "check-asset-licenses: git ls-files failed in $repo" >&2; exit 2; }
assets="$(mktemp)"
trap 'rm -f "$list" "$assets"' EXIT
rc=0
grep -zEi "\.(${extensions})\$" "$list" >"$assets" || rc=$?
((rc <= 1)) || { echo "check-asset-licenses: grep failed" >&2; exit 2; }
while IFS= read -r -d '' file; do
  checked=$((checked + 1))
  if ! license="$(recorded_license "$file")"; then
    echo "check-asset-licenses: ${file} has no license recorded in ${record##*/}" >&2
    bad=$((bad + 1))
  elif ! license_allowed "$license"; then
    echo "check-asset-licenses: ${file} is recorded under ${license}, which is not on the allowlist" >&2
    bad=$((bad + 1))
  fi
done <"$assets"
((checked > 0)) || { echo "check-asset-licenses: no image or font is tracked in $repo; the check read nothing" >&2; exit 2; }
((bad == 0)) || { echo "check-asset-licenses: ${bad} of ${checked} asset(s) not recorded or not allowed" >&2; exit 1; }
echo "check-asset-licenses: ${checked} asset(s), every license recorded and allowed"
