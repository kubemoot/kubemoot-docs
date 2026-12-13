#!/usr/bin/env bash
# Checks that the pages of a site (a directory of HTML, the built site or what fetch-site.sh
# downloaded) load nothing from third parties: every script, stylesheet, frame, image, font and
# preload URL is on the site or on a host listed in scripts/third-party-hosts.txt, and no page
# carries a known tracker or analytics marker. Links the reader may click (a, area) are not loads.
#   scripts/check-third-party.sh [PAGES_DIR]      (HOSTS=file overrides the host list)
# Exit: 0 clean, 1 a third-party load or tracker, 2 no pages.
set -euo pipefail

here="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
dir="${1:-$here/../public}"
hosts="${HOSTS:-$here/third-party-hosts.txt}"
trackers='google-analytics|googletagmanager|gtag\(|doubleclick|facebook\.net|connect\.facebook|hotjar|segment\.(io|com)|mixpanel|plausible\.io|matomo|clarity\.ms|fullstory|amplitude\.com|posthog|sentry\.io|intercom'
own='kubemoot\.org|localhost|127\.0\.0\.1'

mapfile -d '' -t pages < <(find "$dir" -name '*.html' -print0)
((${#pages[@]} > 0)) || { echo "check-third-party: no HTML pages in $dir" >&2; exit 2; }
allowed="$({ grep -v -e '^[[:space:]]*#' -e '^[[:space:]]*$' "$hosts" || true; } | sed 's/\./\\./g' | paste -sd'|')"
[[ -z "$allowed" ]] || own="${own}|${allowed}"

bad=0
# Loads: src and href of non-anchor elements, and url() in inline styles; a host is what follows https:// or //.
loads="$(grep -ohE '<(script|img|iframe|link|source|embed|video|audio|input)[^>]*(src|href)=("[^"]*"|[^ >]*)|url\(["'"'"']?(https?:)?//[^)"'"'"']*' "${pages[@]}" \
  | grep -oE '(https?:)?//[A-Za-z0-9.-]+' | sed -E 's#^(https?:)?//##' | sort -u || true)"
while IFS= read -r host; do
  [[ -n "$host" ]] || continue
  if ! grep -qE "^(.*\\.)?(${own})\$" <<<"$host"; then
    echo "check-third-party: pages load from ${host}, which is not on the site or in $(basename "$hosts")" >&2
    bad=$((bad + 1))
  fi
done <<<"$loads"
# Tracker markers count in the loading elements and inline scripts, not in prose that names a product.
if hits="$(grep -ohiE '<(script|img|iframe|link|embed)[^>]*>[^<]{0,4000}' "${pages[@]}" | grep -oiE "$trackers" | sort -u)" && [[ -n "$hits" ]]; then
  echo "check-third-party: tracker marker(s) in the pages: $(paste -sd' ' <<<"$hits")" >&2
  bad=$((bad + 1))
fi
((bad == 0)) || exit 1
echo "check-third-party: ${#pages[@]} page(s) load nothing from third parties beyond the allowed hosts"
