#!/usr/bin/env bash
# Accessibility check of a served site at WCAG 2.2 level AA: axe-core in Chrome over the pages
# of its sitemap (or the pages given). Any violation fails the run and is named.
#   scripts/check-a11y.sh BASE_URL [PATH...]   (CHROME_BIN names Chrome; CHECK_LINKS_INSECURE=1 skips TLS verification)
# Exit: 0 no violations, 1 violations, 2 a run error.
set -euo pipefail

here="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=scripts/sitemap-lib.sh
. "$here/sitemap-lib.sh"
base="${1:?usage: check-a11y.sh BASE_URL [PATH...]}"
base="${base%/}"
shift
[[ -x "${CHROME_BIN:-}" ]] || { echo "check-a11y: CHROME_BIN is not an executable Chrome" >&2; exit 2; }
[[ -d "$here/staging-tools/node_modules" ]] || { echo "check-a11y: install the Staging tools first (npm ci --prefix scripts/staging-tools)" >&2; exit 2; }

if (($# > 0)); then
  pages=""
  for path in "$@"; do pages+="${base}${path}"$'\n'; done
else
  pages="$(sitemap_pages "$base")" || exit 2
fi
flags=()
[[ "${CHECK_LINKS_INSECURE:-0}" = 1 ]] && flags+=(--insecure)
mapfile -t urls <<<"$pages"
node "$here/staging-tools/a11y-check.mjs" "${flags[@]}" "${urls[@]}"
