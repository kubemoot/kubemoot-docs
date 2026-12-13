#!/usr/bin/env bash
# Downloads the pages of a served site's sitemap into a directory (DIR/<path>/index.html), as
# served, so the checks that read HTML run on what the preview answers with, offline and once.
#   scripts/fetch-site.sh BASE_URL DIR        (CHECK_LINKS_INSECURE=1 skips TLS verification)
# Exit: 0 every page fetched, 2 no sitemap or a page that could not be fetched.
set -euo pipefail

here="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=scripts/sitemap-lib.sh
. "$here/sitemap-lib.sh"
base="${1:?usage: fetch-site.sh BASE_URL DIR}"
dir="${2:?usage: fetch-site.sh BASE_URL DIR}"
base="${base%/}"

pages="$(sitemap_pages "$base")" || exit 2
count=0
while IFS= read -r url; do
  path="${url#"$base"}"
  mkdir -p "${dir}${path}"
  site_curl -o "${dir}${path%/}/index.html" "$url" || { echo "fetch-site: cannot fetch ${path:-/} from $(site_label "$base")" >&2; exit 2; }
  count=$((count + 1))
done <<<"$pages"
echo "fetch-site: ${count} page(s) from $(site_label "$base") into ${dir}"
