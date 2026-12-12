#!/usr/bin/env bash
# Checks the internal links and anchors of a built site (default ./public) offline with
# lychee (pinned in scripts/tool-versions): every link to a page, a file, or a heading anchor
# on the site must resolve. Absolute links to https://kubemoot.org/ are checked against the
# build, a link to a directory page such as /docs/reference/models#binding is checked against
# that page's index.html, llms.txt and the other text files are scanned along with the HTML (the
# llms.txt check in check-site.sh stays as well), and links to other sites are not fetched (--offline); the live
# site check covers those.
#   scripts/check-links.sh [PUBLIC_DIR]
set -euo pipefail

here="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=scripts/check-tools-lib.sh
. "$here/check-tools-lib.sh"

public="$(cd "${1:-$here/../public}" && pwd)"
[[ -f "$public/index.html" ]] || {
  echo "check-links: $public has no index.html; build the site first (make build-site)" >&2
  exit 2
}
lychee="$(tool_bin lychee)"

# Remaps (the first that matches applies, they do not chain): the site's own absolute URLs
# become files in the build; a directory link with an anchor (the last path segment has no
# dot) names the directory's index.html, because lychee finds no fragment in a bare directory.
# lychee exits 2 when links are broken and 1 on a run error.
rc=0
"$lychee" --offline --include-fragments --no-progress --format compact \
  --root-dir "$public" \
  --remap "^https://kubemoot.org/([^#]*/[^/#.]+)#(.+)\$ file://${public}/\$1/index.html#\$2" \
  --remap "^https://kubemoot.org/ file://${public}/" \
  --remap "^(file://[^#]*/[^/#.]+)#(.+)\$ \$1/index.html#\$2" \
  "$public" || rc=$?
case "$rc" in
  0) ;;
  2) echo "check-links: broken internal links or anchors (see above)" >&2; exit 1 ;;
  *) echo "check-links: lychee failed with exit status $rc" >&2; exit 2 ;;
esac
