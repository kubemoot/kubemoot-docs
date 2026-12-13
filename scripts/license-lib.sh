#!/usr/bin/env bash
# Sourced by the license checks. load_allowlist FILE reads the allowed SPDX identifiers (one per
# line, # comments); license_allowed EXPRESSION succeeds when an SPDX expression is allowed:
# "A OR B" when either alternative is, "A AND B" only when both are; parentheses are ignored,
# which is exact for the flat expressions npm packages declare.

license_allowed_list=""

load_allowlist() {
  [[ -r "$1" ]] || { echo "license: cannot read the allowlist $1" >&2; return 2; }
  license_allowed_list="$(grep -v -e '^[[:space:]]*#' -e '^[[:space:]]*$' "$1")"
}

# alternative_allowed ALT: every AND part of the alternative is on the list.
alternative_allowed() {
  local part rc
  while IFS= read -r part; do
    rc=0
    grep -qxF -- "$part" <<<"$license_allowed_list" || rc=$?
    ((rc <= 1)) || { echo "license: grep failed with exit status $rc" >&2; exit 2; }
    ((rc == 0)) || return 1
  done <<<"${1// AND /$'\n'}"
}

license_allowed() {
  local alt expr="${1//[()]/}"
  while IFS= read -r alt; do
    alternative_allowed "$alt" && return 0
  done <<<"${expr// OR /$'\n'}"
  return 1
}
