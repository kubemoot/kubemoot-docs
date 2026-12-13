#!/usr/bin/env bash
# Checks the internal links and anchors of a built site (default ./public) offline with
# lychee (pinned in scripts/tool-versions): every link to a page, a file, or a heading anchor
# on the site must resolve. Absolute links to https://kubemoot.org/ are checked against the
# build, a link to a directory page such as /docs/reference/models#binding is checked against
# that page's index.html, llms.txt and the other text files are scanned along with the HTML (the
# llms.txt check in check-site.sh stays as well), and links to other sites are not fetched (--offline); the live
# site check covers those.
#   scripts/check-links.sh [PUBLIC_DIR]
#
# Remote mode crawls a served copy of the site (the docs preview) instead:
#   scripts/check-links.sh --remote BASE_URL
# It reads BASE_URL/sitemap.xml (or BASE_URL/docs/sitemap.xml), rewrites each https://kubemoot.org
# page to BASE_URL (the same remap applies to the links inside the pages), and has lychee fetch every page and
# check its links and anchors, external links included. A broken internal link or anchor fails
# (exit 1). An external link fails only when it is broken for good (HTTP 404 or 410); a timeout,
# a 5xx, a refusal or a network error is reported as a warning and never fails the run, so a
# flaky third-party site cannot block a release. CHECK_LINKS_INSECURE=1 skips TLS verification
# (the LAN preview's certificate ends at the Gateway); CHECK_LINKS_DEADLINE (seconds) bounds the run.
# Exit: 0 passed, 1 broken links, 2 a run error.
set -euo pipefail

here="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=scripts/check-tools-lib.sh
. "$here/check-tools-lib.sh"

site=https://kubemoot.org
say() { echo "check-links: $*" >&2; }
# The statuses that mean a page is gone for good, not flaky.
permanent='[404, 410]'

# sitemap_pages BASE: the sitemap's pages, on BASE. A non-200 sitemap path is not a sitemap.
sitemap_pages() {
  local base="$1" xml path
  local -a curl_args=(-fsSL --max-time 60)
  [[ "${CHECK_LINKS_INSECURE:-0}" = 1 ]] && curl_args+=(-k)
  for path in /sitemap.xml /docs/sitemap.xml; do
    if xml="$(curl "${curl_args[@]}" "${base}${path}")"; then
      grep -o '<loc>[^<]*</loc>' <<<"$xml" | sed -e 's|^<loc>||' -e 's|</loc>$||' -e "s|^${site}|${base}|"
      return 0
    fi
  done
  say "no sitemap at ${base}/sitemap.xml or ${base}/docs/sitemap.xml"
  return 2
}

# classify BASE JSON: prints a line per failing (FAIL) or flaky (warn) link and returns 1 when
# one fails.
classify() {
  local base="$1" json="$2" lines
  lines="$(jq -r --arg base "$base" --argjson gone "$permanent" '
    (.error_map | to_entries[] | .key as $page | .value[]
      | (if (.url | startswith($base + "/")) or ((.status.code // 0) | IN($gone[])) then "FAIL" else "warn" end)
        + " " + .url + " on " + $page + ": " + .status.text),
    (.timeout_map | to_entries[] | .value[] | "warn " + .url + ": timeout")' <<<"$json" | sort -u)"
  [[ -z "$lines" ]] || echo "$lines" >&2
  ! grep -q '^FAIL' <<<"$lines"
}

# remote BASE: the crawl described above.
remote() {
  local base="${1%/}" pages json rc=0
  local -a lychee_args=(--include-fragments --no-progress --format json --max-retries 2 --timeout 30
    --accept '200..=299,429' --remap "^${site}/ ${base}/")
  [[ "${CHECK_LINKS_INSECURE:-0}" = 1 ]] && lychee_args+=(--insecure)
  command -v jq >/dev/null || { say "jq is required"; return 2; }
  pages="$(sitemap_pages "$base")" || return 2
  [[ -n "$pages" ]] || { say "the sitemap lists no pages"; return 2; }
  say "crawling $(wc -l <<<"$pages") page(s) on ${base}"
  # shellcheck disable=SC2086 # one argument per page
  json="$(timeout "${CHECK_LINKS_DEADLINE:-1800}" "$lychee" "${lychee_args[@]}" $pages)" || rc=$?
  case "$rc" in 0|2) ;; *) say "lychee failed with exit status $rc"; return 2 ;; esac
  classify "$base" "$json" || { say "broken internal links, or external links broken for good (FAIL above)"; return 1; }
}

if [[ "${1:-}" = --remote ]]; then
  [[ -n "${2:-}" ]] || { echo "usage: check-links.sh --remote BASE_URL" >&2; exit 2; }
  lychee="$(tool_bin lychee)"
  remote "$2"
  exit $?
fi

public="$(cd "${1:-$here/../public}" && pwd)"
[[ -f "$public/index.html" ]] || {
  say "$public has no index.html; build the site first (make build-site)"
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
  2) say "broken internal links or anchors (see above)"; exit 1 ;;
  *) say "lychee failed with exit status $rc"; exit 2 ;;
esac
