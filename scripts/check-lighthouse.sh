#!/usr/bin/env bash
# Lighthouse CI over a few pages of a served site: each category must reach its minimum score
# (scripts/staging-tools/lighthouserc.json). The minimums are the scores the site had when the
# check was added, recorded in the Docs Quality Gates note; a failure is fixed in the site and the
# minimums are never lowered to pass. The performance score is a warning only (it is measured through
# the in-cluster preview and varies with the runner's load); the accessibility, best-practices and SEO
# minimums fail the run. Chrome ignores certificate errors only when CHECK_LINKS_INSECURE=1.
#   scripts/check-lighthouse.sh BASE_URL [PATH...]     (CHROME_PATH names Chrome; LHCI_RUNS = runs per page, default 3;
#                                                       LHCI_CONFIG = the config file; LHCI_BIN = the lhci to run, for the tests only)
# The audits is-on-https and redirects-http are skipped (lighthouserc.json): the preview is plain HTTP and the
# redirect lives at the Cloudflare edge. A measured page whose final URL leaves BASE_URL is a run error, so a
# redirect can never measure another site; a run that leaves no report is an error too, so the check never
# passes without looking. The scheme, host and port must match; a default port (:80 on http, :443 on https) is
# dropped from both sides first.
# Exit: 0 every score reached, 1 a score is below its minimum, 2 a run error.
set -euo pipefail

here="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
base="${1:?usage: check-lighthouse.sh BASE_URL [PATH...]}"
shift
[[ $# -gt 0 ]] || set -- / /docs/ /docs/introduction/install/
command -v jq >/dev/null || { echo "check-lighthouse: jq is required" >&2; exit 2; }
[[ -x "${CHROME_PATH:-}" ]] || { echo "check-lighthouse: CHROME_PATH is not an executable Chrome" >&2; exit 2; }
# lighthouserc.json skips the audits is-on-https and redirects-http (collect.settings.skipAudits), which removes
# them from the category scores: the preview is plain HTTP by design (in-cluster, no TLS), and the HTTPS redirect
# and HSTS live at the Cloudflare edge, so neither can pass there. check-headers.sh checks the headers. No minimum
# is lowered. (JSON takes no comments, and lhci may reject an unknown key, so the reason lives here.)
config="${LHCI_CONFIG:-$here/staging-tools/lighthouserc.json}"
work="$(mktemp -d)"
trap 'rm -rf "$work"' EXIT

# --disable-dev-shm-usage: the runner pods give /dev/shm too little room for a Chrome tab,
# which then crashes (TARGET_CRASHED); Chrome writes that memory to /tmp instead.
flags="--no-sandbox --headless=new --disable-dev-shm-usage"
[[ "${CHECK_LINKS_INSECURE:-0}" != 1 ]] || flags+=" --ignore-certificate-errors"
# Chrome's flags go into a copy of the config: a --collect.settings.* option on the command line
# replaces the config's whole settings object, which silently dropped skipAudits.
[[ -r "$config" ]] || { echo "check-lighthouse: cannot read $config" >&2; exit 2; }
jq --arg flags "$flags" '.ci.collect.settings.chromeFlags = $flags' "$config" >"$work/lighthouserc.json" \
  || { echo "check-lighthouse: $config is not valid JSON" >&2; exit 2; }
skipped="$(jq -c '.ci.collect.settings.skipAudits // [] | if type == "array" then . else error("skipAudits must be a list") end' "$work/lighthouserc.json")" \
  || { echo "check-lighthouse: skipAudits in $config must be a list of audit ids" >&2; exit 2; }
args=(--config="$work/lighthouserc.json" --collect.numberOfRuns="${LHCI_RUNS:-3}")
for path in "$@"; do args+=(--collect.url="${base%/}${path}"); done
cd "$work"
lhci="${LHCI_BIN:-$here/staging-tools/node_modules/.bin/lhci}"
[[ -x "$lhci" ]] || { echo "check-lighthouse: install the Staging tools first (npm ci --prefix scripts/staging-tools)" >&2; exit 2; }
rc=0
"$lhci" collect "${args[@]}" >&2 || rc=$?
((rc == 0)) || { echo "check-lighthouse: lighthouse failed to collect (exit $rc)" >&2; exit 2; }
# Every measured page must end on the base URL: a redirect elsewhere would score another site.
# norm URL: the URL without a default port.
norm() { sed -E 's#^(http://[^/:]+):80(/|$)#\1\2#; s#^(https://[^/:]+):443(/|$)#\1\2#' <<<"$1"; }
nbase="$(norm "${base%/}")"
reports=(.lighthouseci/lhr-*.json)
[[ -e "${reports[0]}" ]] || { echo "check-lighthouse: lighthouse wrote no report, so no page was checked" >&2; exit 2; }
for lhr in "${reports[@]}"; do
  # A skipped audit must be absent from every report; if it is present, the settings were ignored.
  if jq -e --argjson skip "$skipped" '[$skip[] as $id | .audits[$id] // empty] | length > 0' "$lhr" >/dev/null; then
    echo "check-lighthouse: $lhr holds an audit the config skips; Lighthouse ignored the settings" >&2
    exit 2
  fi
  final="$(norm "$(jq -r '.finalDisplayedUrl // .finalUrl' "$lhr")")"
  [[ "$final" == "${nbase}/"* || "$final" == "$nbase" ]] \
    || { echo "check-lighthouse: $(jq -r '.requestedUrl' "$lhr") ended on ${final}, outside ${nbase}/" >&2; exit 2; }
done
# failing_audits: for each page Lighthouse measured, the scored audits that cost points in a gated
# category (one line each: category, audit id, score, title), so a failure names its cause. Best
# effort: it never changes the exit status. The categories are the ones lighthouserc.json gates
# with "error"; keep the two lists together.
failing_audits() {
  local lhr
  for lhr in .lighthouseci/lhr-*.json; do
    [[ -e "$lhr" ]] || continue
    jq -r '. as $r | .finalDisplayedUrl as $u
      | ["accessibility", "best-practices", "seo"][] as $c
      | ($r.categories[$c].auditRefs // [])[] | select(.weight > 0) | $r.audits[.id] as $a
      | select($a.score != null and $a.score < 1)
      | "check-lighthouse: \($u) \($c) \($a.id) score \($a.score): \($a.title)"' "$lhr" || true
  done | sort -u >&2 || true
}
"$lhci" assert "${args[@]}" || {
  failing_audits || true
  echo "check-lighthouse: a score is below its minimum (the audits that cost points are listed above)" >&2
  exit 1
}
