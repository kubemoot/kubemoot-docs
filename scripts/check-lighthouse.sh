#!/usr/bin/env bash
# Lighthouse CI over a few pages of a served site: each category must reach its minimum score
# (scripts/staging-tools/lighthouserc.json). The minimums are the scores the site had when the
# check was added, recorded in the Docs Quality Gates note; a failure is fixed in the site and the
# minimums are never lowered to pass. The performance score is a warning only (it is measured through
# the in-cluster preview and varies with the runner's load); the accessibility, best-practices and SEO
# minimums fail the run. Chrome ignores certificate errors only when CHECK_LINKS_INSECURE=1.
#   scripts/check-lighthouse.sh BASE_URL [PATH...]     (CHROME_PATH names Chrome; LHCI_RUNS = runs per page, default 3;
#                                                       LHCI_CONFIG = the config file)
# Exit: 0 every score reached, 1 a score is below its minimum, 2 a run error.
set -euo pipefail

here="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
base="${1:?usage: check-lighthouse.sh BASE_URL [PATH...]}"
shift
[[ $# -gt 0 ]] || set -- / /docs/ /docs/introduction/quickstart/
[[ -x "${CHROME_PATH:-}" ]] || { echo "check-lighthouse: CHROME_PATH is not an executable Chrome" >&2; exit 2; }
config="${LHCI_CONFIG:-$here/staging-tools/lighthouserc.json}"
work="$(mktemp -d)"
trap 'rm -rf "$work"' EXIT

# --disable-dev-shm-usage: the runner pods give /dev/shm too little room for a Chrome tab,
# which then crashes (TARGET_CRASHED); Chrome writes that memory to /tmp instead.
flags="--no-sandbox --headless=new --disable-dev-shm-usage"
[[ "${CHECK_LINKS_INSECURE:-0}" != 1 ]] || flags+=" --ignore-certificate-errors"
args=(--config="$config" --collect.settings.chromeFlags="${flags}"
  --collect.numberOfRuns="${LHCI_RUNS:-3}")
for path in "$@"; do args+=(--collect.url="${base%/}${path}"); done
cd "$work"
lhci="$here/staging-tools/node_modules/.bin/lhci"
[[ -x "$lhci" ]] || { echo "check-lighthouse: install the Staging tools first (npm ci --prefix scripts/staging-tools)" >&2; exit 2; }
rc=0
"$lhci" collect "${args[@]}" >&2 || rc=$?
((rc == 0)) || { echo "check-lighthouse: lighthouse failed to collect (exit $rc)" >&2; exit 2; }
"$lhci" assert "${args[@]}" || { echo "check-lighthouse: a score is below its minimum (see above)" >&2; exit 1; }
