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
# The host list: "HOST" allows every kind of load; "HOST img" allows images only. A "#" starts a comment (the reason).
host_regex() { # host_regex KIND: the allowed hosts of a kind as one regex alternation
  { sed -E 's/[[:space:]]*#.*$//' "$hosts" | awk -v kind="$1" 'NF == 1 && kind == "all" { print $1 } NF == 2 && $2 == kind { print $1 }' || true; } | sed 's/\./\\./g' | paste -sd'|'
}
allowed="$(host_regex all)"
allowed_img="$(host_regex img)"
[[ -z "$allowed" ]] || own="${own}|${allowed}"

bad=0
# Loads: src and href of non-anchor elements, and url() in inline styles; a host is what follows https:// or //.
# Each load is printed as "KIND HOST", the KIND being the element name, or "url" for a url() in a style.
loads="$(grep -ohE '<(script|img|iframe|link|source|embed|video|audio|input)[^>]*(src|href)=("[^"]*"|[^ >]*)|url\(["'"'"']?(https?:)?//[^)"'"'"']*' "${pages[@]}" \
  | awk '{ tag = "url"; if (match($0, /^<[a-z]+/)) tag = substr($0, 2, RLENGTH - 1); rest = $0
           while (match(rest, /(https?:)?\/\/[A-Za-z0-9.-]+/)) { h = substr(rest, RSTART, RLENGTH); sub(/^(https?:)?\/\//, "", h); print tag, h; rest = substr(rest, RSTART + RLENGTH) } }' \
  | sort -u || true)"
while read -r kind host; do
  [[ -n "$host" ]] || continue
  grep -qE "^(.*\\.)?(${own})\$" <<<"$host" && continue
  [[ "$kind" = img && -n "$allowed_img" ]] && grep -qE "^(${allowed_img})\$" <<<"$host" && continue
  echo "check-third-party: pages load ${kind} from ${host}, which is not on the site or in $(basename "$hosts")" >&2
  bad=$((bad + 1))
done <<<"$loads"
# Tracker markers count in the loading elements and inline scripts, not in prose that names a product.
if hits="$(grep -ohiE '<(script|img|iframe|link|embed)[^>]*>[^<]{0,4000}' "${pages[@]}" | grep -oiE "$trackers" | sort -u)" && [[ -n "$hits" ]]; then
  echo "check-third-party: tracker marker(s) in the pages: $(paste -sd' ' <<<"$hits")" >&2
  bad=$((bad + 1))
fi
((bad == 0)) || exit 1
echo "check-third-party: ${#pages[@]} page(s) load nothing from third parties beyond the allowed hosts"
