#!/usr/bin/env bash
# Sourced by the checks that read a served site.
#   site_curl ARG...        curl with the one set of options these checks use (fail on HTTP errors, follow
#                           redirects, a 60 s limit); CHECK_LINKS_INSECURE=1 skips TLS verification, for the
#                           LAN preview whose certificate ends at the Gateway; SITE_CURL_NOFAIL=1 keeps
#                           the response of an HTTP error (a 404 page's headers)
#   site_label BASE         what a message calls the site: SITE_LABEL when set (the Staging jobs set it to
#                           "the preview" so the address never reaches a log), else BASE
#   sitemap_locs XML        the <loc> URLs of sitemap text, one per line (minified XML included)
#   sitemap_pages BASE      the pages of BASE/sitemap.xml (or BASE/docs/sitemap.xml), the
#                           https://kubemoot.org prefix replaced by BASE; returns 2 when the site has no
#                           sitemap or lists a page that is not under BASE

site_curl() {
  local -a args=(-fsSL --max-time 60)
  [[ "${SITE_CURL_NOFAIL:-0}" = 1 ]] && args=(-sSL --max-time 60)
  [[ "${CHECK_LINKS_INSECURE:-0}" = 1 ]] && args+=(-k)
  curl "${args[@]}" "$@"
}

site_label() { echo "${SITE_LABEL:-$1}"; }

sitemap_locs() {
  grep -o '<loc>[^<]*</loc>' <<<"$1" | sed -e 's|^<loc>||' -e 's|</loc>$||'
}

sitemap_pages() {
  local base="$1" public="${SITEMAP_PUBLIC_URL:-https://kubemoot.org}" xml path url pages=""
  for path in /sitemap.xml /docs/sitemap.xml; do
    if xml="$(site_curl "${base}${path}")"; then
      # Literal, anchored prefix tests (quoted patterns match as text, never as a regular expression).
      while IFS= read -r url; do
        [[ -n "$url" ]] || continue
        [[ "$url" != "$public"* ]] || url="${base}${url#"$public"}"
        # A page outside BASE would be fetched from, and its links checked on, another site.
        if [[ "$url" != "${base}/"* ]]; then
          echo "sitemap: $(site_label "$base") lists a page that is not under it" >&2
          return 2
        fi
        pages+="${url}"$'\n'
      done < <(sitemap_locs "$xml")
      printf '%s' "$pages"
      return 0
    fi
  done
  echo "sitemap: $(site_label "$base") has no sitemap at /sitemap.xml or /docs/sitemap.xml" >&2
  return 2
}
