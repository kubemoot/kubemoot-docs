#!/usr/bin/env bash
# Validates the HTML of a directory of pages (the built site, or what fetch-site.sh downloaded
# from the preview) with html-validate and the rules of scripts/staging-tools/.htmlvalidate.json.
#   scripts/check-html.sh PAGES_DIR
# Exit: 0 valid, 1 a page has problems, 2 a run error.
set -euo pipefail

here="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
dir="${1:?usage: check-html.sh PAGES_DIR}"
[[ -d "$here/staging-tools/node_modules" ]] || { echo "check-html: install the Staging tools first (npm ci --prefix scripts/staging-tools)" >&2; exit 2; }
exec node "$here/staging-tools/html-check.mjs" "$dir"
