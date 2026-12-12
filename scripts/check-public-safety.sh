#!/usr/bin/env bash
# Fails when public documentation holds an internal name or a secret: the homelab's LAN
# domain, the Harbor registry host, 192.168 addresses, Harbor robot account names, and token
# patterns (GitHub, GitLab, AWS keys, private key headers). Then runs gitleaks (pinned in
# scripts/tool-versions) over the repository. Findings print the file, line and pattern
# name, never the matched text. Real false positives go in ROOT/.public-safety-allow as
# "PATH|PATTERN|REASON" lines.
#   scripts/check-public-safety.sh [ROOT]     (default: the repository)
set -euo pipefail

here="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=scripts/check-tools-lib.sh
. "$here/check-tools-lib.sh"

root="$(cd "${1:-$here/..}" && pwd)"
allow="$root/.public-safety-allow"
me="check-public-safety"

# name|extended regular expression (the harbor host is spelled with a class so that this
# file does not match its own pattern)
patterns=(
  'lan-domain|lan[.]dijure[.]com'
  'harbor-host|harbor-homela[b]'
  'private-address|192[.]168[.][0-9]'
  'robot-account|robot[$][A-Za-z0-9_-]'
  'github-token|gh[pousr]_[A-Za-z0-9]{20,}'
  'github-fine-grained-token|github_pa[t]_[A-Za-z0-9_]{20,}'
  'gitlab-token|glpa[t]-[A-Za-z0-9_-]{20,}'
  'aws-access-key|AKI[A][0-9A-Z]{16}'
  'private-key|-----BEGIN [A-Z ]*PRIVATE KEY'
)

# An allowlist line must hold PATH|PATTERN|REASON with a reason.
validate_allowlist() {
  local line path pattern reason n=0
  [[ -f "$allow" ]] || return 0
  while IFS= read -r line; do
    n=$((n + 1))
    [[ -z "$line" || "$line" == '#'* ]] && continue
    IFS='|' read -r path pattern reason <<<"$line"
    if [[ -z "$path" || -z "$pattern" || -z "${reason// /}" ]]; then
      echo "$me: .public-safety-allow line $n needs PATH|PATTERN|REASON" >&2
      return 1
    fi
  done <"$allow"
}

allowed() { # allowed PATH PATTERN
  [[ -f "$allow" ]] || return 1
  grep -qE "^$(printf '%s' "$1" | sed 's/[][\.*^$/]/\\&/g')[|]($2|[*])[|]" "$allow"
}

scan_pattern() { # scan_pattern NAME REGEX: prints file:line:name for every unallowed match
  local name="$1" regex="$2" hit file
  while IFS= read -r hit; do
    file="${hit%%:*}"
    file="${file#"$root"/}"
    allowed "$file" "$name" || echo "${file}:$(cut -d: -f2 <<<"$hit"):${name}"
  done < <(grep -rInE --exclude-dir=.git --exclude-dir=node_modules --exclude-dir=public \
    --exclude-dir=resources --exclude-dir=.tools --exclude-dir=_docs \
    --exclude=.public-safety-allow -e "$regex" "$root" || true)
}

run_gitleaks() {
  local gitleaks mode=dir
  gitleaks="$(tool_bin gitleaks)"
  [[ -e "$root/.git" ]] && mode=git
  "$gitleaks" "$mode" --no-banner --redact --exit-code 1 "$root" >&2
}

validate_allowlist || exit 2
found=0
for entry in "${patterns[@]}"; do
  hits="$(scan_pattern "${entry%%|*}" "${entry#*|}")"
  if [[ -n "$hits" ]]; then
    echo "${me}: ${hits//$'\n'/$'\n'${me}: }" >&2
    found=1
  fi
done
if ((found == 1)); then
  echo "$me: internal names or secrets in public files (list above; add real false positives to .public-safety-allow with a reason)" >&2
fi
run_gitleaks || found=1
exit "$found"
