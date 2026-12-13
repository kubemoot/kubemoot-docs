#!/usr/bin/env bash
# Waits until the docs preview serves the docs candidate being staged, by state: it reads the
# build stamp the site build writes (/docs/build-sha.txt, the commit the site was built from)
# and returns as soon as that commit is the one wanted. The deadline is a safety net for a
# preview that never takes the candidate (a failed candidate build, a stuck deploy), not the
# way the wait normally ends.
#   scripts/wait-for-preview.sh BASE_URL COMMIT
# Env: WAIT_DEADLINE (seconds, default 1800), WAIT_INTERVAL (seconds between reads, default 15),
#   CHECK_LINKS_INSECURE=1 (skip TLS verification, for the LAN preview's Gateway certificate).
# Exit: 0 the preview serves COMMIT, 1 the deadline passed, 2 usage.
set -euo pipefail

base="${1:-}"
want="${2:-}"
[[ -n "$base" && -n "$want" ]] || { echo "usage: wait-for-preview.sh BASE_URL COMMIT" >&2; exit 2; }
deadline="${WAIT_DEADLINE:-1800}"
interval="${WAIT_INTERVAL:-15}"
curl_args=(-fsS --max-time 10)
[[ "${CHECK_LINKS_INSECURE:-0}" = 1 ]] && curl_args+=(-k)

got=""
while ((SECONDS < deadline)); do
  got="$(curl "${curl_args[@]}" "${base%/}/docs/build-sha.txt" 2>/dev/null | tr -d '[:space:]')" || got=""
  if [[ "$got" = "$want" ]]; then
    echo "wait-for-preview: ${base} serves ${want}"
    exit 0
  fi
  echo "wait-for-preview: ${base} serves ${got:-nothing yet}, waiting for ${want}"
  sleep "$interval"
done
echo "wait-for-preview: ${base} did not serve ${want} within ${deadline}s (last seen: ${got:-nothing})" >&2
exit 1
