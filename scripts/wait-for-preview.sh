#!/usr/bin/env bash
# Waits until a served site serves the docs candidate being staged, by state: it reads the build
# stamp the site build writes (/docs/build-sha.txt, the commit the site was built from) and returns
# as soon as that commit is the candidate or a descendant of it (git merge-base --is-ancestor, in
# the checkout WAIT_REPO), so a newer candidate built since is accepted. The deadline is a safety
# net for a site that never takes the candidate, not the way the wait normally ends.
#   scripts/wait-for-preview.sh BASE_URL CANDIDATE_COMMIT
# Env: WAIT_DEADLINE (seconds, default 1800), WAIT_INTERVAL (seconds between reads, default 15),
#   WAIT_REPO (a clone holding the candidate, default .), WAIT_FAIL_IF_ABSENT=1 (a site that answers
#   404 for the stamp fails at once: it was never built with one), CHECK_LINKS_INSECURE=1,
#   SITE_LABEL (what messages call the site).
# Exit: 0 the site serves the candidate or a descendant, 1 it did not in time or has no stamp, 2 usage.
set -euo pipefail

here="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=scripts/sitemap-lib.sh
. "$here/sitemap-lib.sh"
base="${1:-}"
want="${2:-}"
[[ -n "$base" && -n "$want" ]] || { echo "usage: wait-for-preview.sh BASE_URL CANDIDATE_COMMIT" >&2; exit 2; }
deadline="${WAIT_DEADLINE:-1800}"
interval="${WAIT_INTERVAL:-15}"
repo="${WAIT_REPO:-.}"
label="$(site_label "$base")"
body="$(mktemp)"
trap 'rm -f "$body"' EXIT

# serves_candidate STAMP: the stamp is the candidate or a descendant of it.
serves_candidate() {
  local stamp="$1"
  [[ "$stamp" =~ ^[0-9a-f]{40}$ ]] || return 1
  [[ "$stamp" = "$want" ]] && return 0
  git -C "$repo" cat-file -e "${stamp}^{commit}" 2>/dev/null || git -C "$repo" fetch -q origin "$stamp" 2>/dev/null || return 1
  git -C "$repo" merge-base --is-ancestor "$want" "$stamp" 2>/dev/null
}

stamp=""
while ((SECONDS < deadline)); do
  code="$(site_curl --max-time 10 -o "$body" -w '%{http_code}' "${base%/}/docs/build-sha.txt" 2>/dev/null)" || true
  stamp="$(tr -d '[:space:]' <"$body" 2>/dev/null || true)"
  if [[ "$code" = 404 && "${WAIT_FAIL_IF_ABSENT:-0}" = 1 ]]; then
    echo "wait-for-preview: ${label} has no build stamp (/docs/build-sha.txt answers 404)" >&2
    exit 1
  fi
  [[ "$code" = 200 ]] || stamp=""
  if serves_candidate "$stamp"; then
    echo "wait-for-preview: ${label} serves ${stamp}, the candidate ${want} or a descendant"
    exit 0
  fi
  echo "wait-for-preview: ${label} serves ${stamp:-no stamp yet}, waiting for ${want} or a descendant"
  sleep "$interval"
done
echo "wait-for-preview: ${label} did not serve ${want} or a descendant within ${deadline}s (last seen: ${stamp:-nothing})" >&2
exit 1
