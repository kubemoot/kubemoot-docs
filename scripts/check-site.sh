#!/usr/bin/env bash
# Checks a built site (default ./public) for the files and tags search engines and social
# link cards need, that third-party scripts are pinned (scripts/check-scripts.sh), and that
# every link in llms.txt resolves to a built page.
#   scripts/check-site.sh [PUBLIC_DIR]
set -euo pipefail

here="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=scripts/sitemap-lib.sh
. "$here/sitemap-lib.sh"
public="${1:-public}"
base="https://kubemoot.org/"
fail=0

bad() {
  echo "check-site: $*" >&2
  fail=1
}

for f in index.html 404.html robots.txt sitemap.xml llms.txt social/kubemoot.png; do
  [[ -s "$public/$f" ]] || bad "missing or empty: $f"
done

grep -q '^Sitemap: https://kubemoot.org/sitemap.xml' "$public/robots.txt" 2>/dev/null ||
  bad "robots.txt does not point at the sitemap"
if sitemap_locs "$(cat "$public/sitemap.xml" 2>/dev/null)" | grep -qv '^https://kubemoot\.org/'; then
  bad "sitemap.xml has a URL outside https://kubemoot.org/"
fi

# The home page and the install page carry the description, share, and canonical tags.
for page in index.html docs/introduction/install/index.html; do
  # Minified HTML drops attribute quotes, so each pattern allows them.
  for tag in 'name="?description"? content="?[^ >]' 'property="?og:title' 'property="?og:description' \
    'property="?og:image"? content="?https://kubemoot.org/social/kubemoot.png' 'property="?og:url' 'property="?og:type' \
    'name="?twitter:card"? content="?summary_large_image' 'rel="?canonical"? href="?https://kubemoot.org/'; do
    grep -qE -- "$tag" "$public/$page" 2>/dev/null || bad "$page lacks: $tag"
  done
done

# Third-party scripts must be pinned (exact version and integrity hash).
"$(dirname "$0")/check-scripts.sh" "$public" || fail=1

# Every llms.txt link maps to a built page or file.
count=0
while read -r url; do
  path="${url#"$base"}"
  path="${path%%#*}"
  if [[ -f "$public/$path" || -f "$public/${path}index.html" ]]; then
    count=$((count + 1))
  else
    bad "llms.txt links to a page that is not built: $url"
  fi
done < <(grep -o '](https://kubemoot.org/[^)]*)' "$public/llms.txt" 2>/dev/null | sed 's/^](//; s/)$//')
((count > 0)) || bad "llms.txt has no links to the site"

((fail == 0)) || exit 1
echo "check-site: ok ($count llms.txt links resolve)"
