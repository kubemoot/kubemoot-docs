#!/usr/bin/env bash
# Link checks with lychee (pinned in tapes/tool-versions), in four modes.
#
#   scripts/check-links.sh [PUBLIC_DIR]
#     The internal links and anchors of a built site (default ./public), offline: every link to a
#     page, a file, or a heading anchor on the site must resolve. Absolute links to
#     https://kubemoot.org/ are checked against the build, a link to a directory page such as
#     /docs/reference/models#binding against that page's index.html, llms.txt and the other text
#     files are scanned along with the HTML, and links to other sites are not fetched (--offline).
#
#   scripts/check-links.sh --urls FILE [PUBLIC_DIR]
#     The same offline check for a list of URLs (one per line), as the Publish Release dry run
#     does for the URLs the repositories ship: each must exist in the build about to be published.
#
#   scripts/check-links.sh --remote BASE_URL
#     A crawl of a served copy of the site. It reads BASE_URL/sitemap.xml (or /docs/sitemap.xml),
#     rewrites each https://kubemoot.org page to BASE_URL (the same remap applies to the links
#     inside the pages), and has lychee fetch every page and check its links and anchors, external
#     links included. A broken internal link or anchor, or an internal link that times out, fails
#     (exit 1). An external link fails only when it is broken for good (HTTP 404 or 410); a
#     timeout, a 5xx, a refusal or a network error is a warning, so a flaky third-party site
#     cannot block a release.
#
#   scripts/check-links.sh --live-urls FILE
#     A list of URLs against the live site: every URL must answer.
#
# The offline modes take the addresses that the site's Worker (worker/index.js) redirects as
# present: the build holds no file for them. They need node to read those paths.
#
# Environment: CHECK_LINKS_INSECURE=1 skips TLS verification (the LAN preview's certificate ends
# at the Gateway); CHECK_LINKS_DEADLINE (seconds) bounds a crawl; SITE_LABEL names the site in
# messages (the Staging jobs set "the preview", so the address never reaches a log).
# --accept 200..=299,429: a 429 means the site is rate limiting, not that the link is broken.
# Exit: 0 passed, 1 broken links, 2 a run error.
set -euo pipefail

here="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=scripts/check-tools-lib.sh
. "$here/check-tools-lib.sh"
# shellcheck source=scripts/sitemap-lib.sh
. "$here/sitemap-lib.sh"

site=https://kubemoot.org
say() { echo "check-links: $*" >&2; }
# The statuses that mean a page is gone for good, not flaky.
permanent='[404, 410]'

# worker_paths: prints the paths the site's Worker answers with a redirect on the apex host.
# worker/index.js is the only place they are written.
worker_paths() {
  node --input-type=module -e 'const { GET_KMOOT_PATH } = await import(process.argv[1]); console.log(GET_KMOOT_PATH);' \
    "$here/../worker/index.js"
}

# offline_args PUBLIC_DIR: sets offline_args, the lychee options of every offline check.
offline_args_for() {
  local public="$1" paths path query='/?([?][^#]*)?$'
  paths="$(worker_paths)" || { say "cannot read the redirected paths from worker/index.js (is node installed?)"; return 2; }
  offline_args=(--offline --include-fragments --no-progress --root-dir "$public")
  # A redirected address, absolute or root-relative, with or without a trailing slash or a
  # query, stands for a page that exists (the home page).
  while IFS= read -r path; do
    offline_args+=(--remap "^https://kubemoot[.]org${path}${query} file://${public}/index.html"
      --remap "^file://${public}${path}${query} file://${public}/index.html")
  done <<<"$paths"
  offline_args+=(--remap "^https://kubemoot\\.org\$ file://${public}/"
    --remap "^https://kubemoot\\.org([?#].*)\$ file://${public}/\${1}"
    --remap "^https://kubemoot.org/([^#]*/)#(.+)\$ file://${public}/\${1}index.html#\${2}"
    --remap "^https://kubemoot.org/([^#]*/[^/#.]+)#(.+)\$ file://${public}/\${1}/index.html#\${2}"
    --remap "^https://kubemoot.org/ file://${public}/"
    --remap "^(file://[^#]*/[^/#.]+)#(.+)\$ \${1}/index.html#\${2}")
}

# offline PUBLIC_DIR INPUT...: lychee over local inputs, links resolved against the build.
# Remaps (the first that matches applies, they do not chain): the site's own absolute URLs
# become files in the build; a directory link with an anchor (the last path segment has no
# dot, or a trailing slash) names the directory's index.html, because lychee finds no fragment in a
# bare directory.
# lychee exits 2 when links are broken and 1 on a run error.
offline() {
  local public="$1" rc=0
  shift
  offline_args_for "$public" || return 2
  "$lychee" "${offline_args[@]}" --format compact "$@" || rc=$?
  case "$rc" in
    0) ;;
    2) say "broken internal links or anchors (see above)"; return 1 ;;
    *) say "lychee failed with exit status $rc"; return 2 ;;
  esac
}

# classify BASE JSON: prints a line per failing (FAIL) or flaky (warn) link and returns 1 when
# one fails. A link under BASE is the site's own: any error or timeout fails. Elsewhere only a
# status that is gone for good fails.
classify() {
  local base="$1" json="$2" lines label
  label="$(site_label "$base")"
  lines="$(jq -r --arg base "$base" --argjson gone "$permanent" '
    (.error_map | to_entries[] | .key as $page | .value[]
      | (if (.url | startswith($base + "/")) or ((.status.code // 0) | IN($gone[])) then "FAIL" else "warn" end)
        + " " + .url + " on " + $page + ": " + .status.text),
    (.timeout_map | to_entries[] | .key as $page | .value[]
      | (if (.url | startswith($base + "/")) then "FAIL" else "warn" end)
        + " " + .url + " on " + $page + ": timeout")' <<<"$json" | sort -u)"
  [[ -z "$lines" ]] || echo "${lines//"$base"/$label}" >&2
  ! grep -q '^FAIL' <<<"$lines"
}

# crawl BASE INPUT...: lychee over remote inputs (pages or a URL list), classified.
crawl() {
  local base="$1" json rc=0
  shift
  local -a args=(--include-fragments --no-progress --format json --max-retries 2 --timeout "${CHECK_LINKS_TIMEOUT:-30}"
    --accept '200..=299,429'
    --remap "^https://kubemoot\\.org\$ ${base}/" --remap "^https://kubemoot\\.org([?#].*)\$ ${base}/\${1}"
    --remap "^${site}/ ${base}/")
  [[ "${CHECK_LINKS_INSECURE:-0}" = 1 ]] && args+=(--insecure)
  json="$(timeout "${CHECK_LINKS_DEADLINE:-1800}" "$lychee" "${args[@]}" "$@")" || rc=$?
  case "$rc" in 0|2) ;; *) say "lychee failed with exit status $rc"; return 2 ;; esac
  if [[ -n "${EXPECT_TOTAL:-}" ]] && [[ "$(jq -r '.total' <<<"$json")" != "$EXPECT_TOTAL" ]]; then
    say "lychee checked $(jq -r '.total' <<<"$json") link(s) but the list holds ${EXPECT_TOTAL}"
    return 2
  fi
  classify "$base" "$json" || { say "broken internal links, or external links broken for good (FAIL above)"; return 1; }
}

# remote BASE: the sitemap crawl.
remote() {
  local base="${1%/}" pages
  command -v jq >/dev/null || { say "jq is required"; return 2; }
  pages="$(sitemap_pages "$base")" || return 2
  [[ -n "$pages" ]] || { say "the sitemap lists no pages"; return 2; }
  say "crawling $(wc -l <<<"$pages") page(s) on $(site_label "$base")"
  mapfile -t list <<<"$pages"
  crawl "$base" "${list[@]}"
}

# normalize_urls IN OUT: the URL list as a hard gate takes it: blank lines dropped, a bare
# https://kubemoot.org (or one with only a query or a fragment) made https://kubemoot.org/, duplicates
# removed. Any line that is not under https://kubemoot.org/ afterwards fails (exit 1): the list is
# only ever checked against this site, so a foreign URL is an error, not a skipped line.
normalize_urls() {
  local bad
  sed -E -e 's/^[[:space:]]+//' -e 's/[[:space:]]+$//' -e '/^$/d' -e 's#^(https://kubemoot\.org)([?\#]|$)#\1/\2#' "$1" | sort -u >"$2"
  bad="$(grep -v '^https://kubemoot\.org/' "$2" || true)"
  if [[ -n "$bad" ]]; then
    say "the URL list holds a line that is not under https://kubemoot.org/: $(head -n 1 <<<"$bad")"
    return 1
  fi
}

# offline_urls PUBLIC FILE: the offline check of a normalized URL list with the totals verified:
# lychee must have read exactly one link per line and found every one.
offline_urls() {
  local public="$1" urlfile="$2" json n rc=0
  n="$(wc -l <"$urlfile")"
  command -v jq >/dev/null || { say "jq is required"; return 2; }
  offline_args_for "$public" || return 2
  json="$("$lychee" "${offline_args[@]}" --format json "$urlfile")" || rc=$?
  case "$rc" in 0|2) ;; *) say "lychee failed with exit status $rc"; return 2 ;; esac
  if [[ "$(jq -r '.total' <<<"$json")" != "$n" ]]; then
    say "lychee read $(jq -r '.total' <<<"$json") link(s) but the list holds ${n}"
    return 2
  fi
  if [[ "$(jq -r '.successful' <<<"$json")" != "$n" ]]; then
    jq -r '.error_map | to_entries[] | .value[] | "FAIL " + .url + ": " + .status.text' <<<"$json" >&2
    say "URLs missing from the build about to be published (FAIL above)"
    return 1
  fi
}

# url_file FILE: FILE exists and holds at least one URL.
url_file() {
  [[ -s "$1" ]] || { say "the URL list ${1:-} is missing or empty"; return 2; }
}

main() {
  local public
  case "${1:-}" in
    --remote)
      [[ -n "${2:-}" ]] || { say "usage: check-links.sh --remote BASE_URL"; return 2; }
      lychee="$(tool_bin lychee)"
      remote "$2" ;;
    --live-urls)
      command -v jq >/dev/null || { say "jq is required"; return 2; }
      url_file "${2:-}" || return 2
      lychee="$(tool_bin lychee)"
      norm="$(mktemp)"
      trap 'rm -f "${norm:-}"' EXIT
      normalize_urls "$2" "$norm" || return 1
      EXPECT_TOTAL="$(wc -l <"$norm")" crawl "${CHECK_LINKS_LIVE:-$site}" "$norm" ;;
    --urls)
      url_file "${2:-}" || return 2
      public="$(cd "${3:-$here/../public}" && pwd)"
      [[ -f "$public/index.html" ]] || { say "$public has no index.html; build the site first"; return 2; }
      lychee="$(tool_bin lychee)"
      norm="$(mktemp)"
      trap 'rm -f "${norm:-}"' EXIT
      normalize_urls "$2" "$norm" || return 1
      offline_urls "$public" "$norm" ;;
    *)
      public="$(cd "${1:-$here/../public}" && pwd)"
      [[ -f "$public/index.html" ]] || { say "$public has no index.html; build the site first (make build-site)"; return 2; }
      lychee="$(tool_bin lychee)"
      offline "$public" "$public" ;;
  esac
}

main "$@"
