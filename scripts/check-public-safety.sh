#!/usr/bin/env bash
# Fails when public documentation holds an internal name or a secret: any host of the homelab domain
# (the homelab's LAN and public domains, any case), the Harbor registry host, private
# addresses (192.168/16, 10/8 and 172.16/12, matched as whole four-part addresses so that
# version numbers pass), Harbor robot account names, and token patterns (GitHub, GitLab,
# AWS keys, private key headers). Then runs gitleaks (pinned in tapes/tool-versions) over
# the repository history. Findings print the file, line and pattern name, never the
# matched text.
#
# Scope: the files git tracks (git ls-files) when ROOT has a .git, otherwise every file under
# ROOT except the .git, node_modules, public, resources, .tools and _docs directories at ROOT.
# gitleaks runs in git mode (every commit) for a repository and in dir mode otherwise; it
# does not also scan the working tree of a repository, because that tree holds node_modules,
# the built site and downloaded tools that git does not track.
#
# Allowlist: ROOT/.public-safety-allow holds "PATH|PATTERN|REASON" lines. An entry covers
# exactly that file and that pattern name (or * for every pattern), so one entry never hides
# another file or another kind of finding. A line without a reason is an error (exit 2).
#   scripts/check-public-safety.sh [ROOT]     (default: the repository)
set -euo pipefail

here="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=scripts/check-tools-lib.sh
. "$here/check-tools-lib.sh"

root="$(cd "${1:-$here/..}" && pwd)"
allow="$root/.public-safety-allow"
me="check-public-safety"
skipped_dirs=(.git node_modules public resources .tools _docs)

# name|case flag (i = ignore case)|extended regular expression. The Harbor host is spelled
# with a class so that this file does not match its own pattern.
patterns=(
  'dijure-domain|i|[A-Za-z0-9.-]*dijure[.]com'
  'harbor-host|i|harbor-homela[b]'
  'private-address-192|-|(^|[^0-9.])192[.]168[.][0-9]{1,3}[.][0-9]{1,3}([^0-9]|$)'
  'private-address-10|-|(^|[^0-9.])10[.][0-9]{1,3}[.][0-9]{1,3}[.][0-9]{1,3}([^0-9]|$)'
  'private-address-172|-|(^|[^0-9.])172[.](1[6-9]|2[0-9]|3[01])[.][0-9]{1,3}[.][0-9]{1,3}([^0-9]|$)'
  'robot-account|-|robot[$][A-Za-z0-9_-]'
  'github-token|-|gh[pousr]_[A-Za-z0-9]{20,}'
  'github-fine-grained-token|-|github_pa[t]_[A-Za-z0-9_]{20,}'
  'gitlab-token|-|glpa[t]-[A-Za-z0-9_-]{20,}'
  'aws-access-key|-|AKI[A][0-9A-Z]{16}'
  'private-key|-|-----BEGIN [A-Z ]*PRIVATE KEY'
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

# list_files: the NUL-separated paths to scan, relative to ROOT.
list_files() {
  if [[ -e "$root/.git" ]]; then
    git -C "$root" ls-files -z
    return
  fi
  local prune=() dir
  for dir in "${skipped_dirs[@]}"; do prune+=(-path "$root/$dir" -o); done
  find "$root" \( "${prune[@]}" -false \) -prune -o -type f ! -name .public-safety-allow -print0 | sed -z "s|^${root}/||"
}

# scan_pattern NAME FLAG REGEX: prints file:line:name for every unallowed match. Only grep's
# exit status 1 (no match) is a pass; status 2 or more is an error and stops the check.
scan_pattern() {
  local name="$1" flag="$2" regex="$3" opts=(-HInE) hit file rc=0 out
  [[ "$flag" == i ]] && opts+=(-i)
  ((${#files[@]} > 0)) || return 0
  out="$(cd "$root" && grep "${opts[@]}" -e "$regex" -- "${files[@]}")" || rc=$?
  if ((rc > 1)); then
    echo "$me: grep failed (exit $rc) on pattern $name" >&2
    return 2
  fi
  while IFS= read -r hit; do
    [[ -n "$hit" ]] || continue
    file="${hit%%:*}"
    allowed "$file" "$name" || echo "${file}:$(cut -d: -f2 <<<"$hit"):${name}"
  done <<<"$out"
}

run_gitleaks() {
  local gitleaks mode=dir
  gitleaks="$(tool_bin gitleaks)" || return 2
  [[ -e "$root/.git" ]] && mode=git
  "$gitleaks" "$mode" --no-banner --redact --exit-code 1 "$root" >&2
}

validate_allowlist || exit 2
mapfile -d '' files < <(list_files)
found=0
for entry in "${patterns[@]}"; do
  IFS='|' read -r name flag regex <<<"$entry"
  rc=0
  hits="$(scan_pattern "$name" "$flag" "$regex")" || rc=$?
  ((rc == 0)) || exit 2
  if [[ -n "$hits" ]]; then
    echo "${me}: ${hits//$'\n'/$'\n'${me}: }" >&2
    found=1
  fi
done
if ((found == 1)); then
  echo "$me: internal names or secrets in public files (list above; add real false positives to .public-safety-allow with a reason)" >&2
fi
rc=0
run_gitleaks || rc=$?
((rc != 2)) || exit 2
((rc == 0)) || found=1
exit "$found"
