#!/usr/bin/env bash
# Tests scripts/check-public-safety.sh against fixture trees: a clean tree passes; an internal
# name, a 192.168 address, a Harbor robot name, and each token pattern fail; a token only
# gitleaks knows fails; an allowlist entry with a reason lets a match through and one
# without a reason is an error. The fixtures build their secrets at run time, so this file
# holds none.
#   scripts/check-public-safety.test.sh
set -euo pipefail

here="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=scripts/test-lib.sh
. "$here/test-lib.sh"
work="$(mktemp -d)"
trap 'rm -rf "$work"' EXIT
check="$here/check-public-safety.sh"

# tree NAME TEXT: a fixture tree whose one page holds TEXT.
tree() {
  mkdir -p "$work/$1"
  printf '%s\n' "$2" >"$work/$1/page.md"
  echo "$work/$1"
}

expect_status "clean tree passes" 0 "$check" "$(tree clean 'Kubemoot runs on any cluster, see https://kubemoot.org.')"
expect_status "LAN domain fails" 1 "$check" "$(tree lan "See docs.lan.dijure.""com")"
expect_status "Harbor host fails" 1 "$check" "$(tree harbor "Push to harbor-home""lab.example")"
expect_status "192.168 address fails" 1 "$check" "$(tree ip "Open http://192.168.""1.20")"
expect_status "robot account fails" 1 "$check" "$(tree robot "Log in as robot\$ci-""push")"
expect_status "GitHub token fails" 1 "$check" "$(tree ghp "token gh""p_$(printf 'a%.0s' {1..36})")"
expect_status "GitHub fine-grained token fails" 1 "$check" "$(tree pat "token github_""pat_$(printf 'b%.0s' {1..30})")"
expect_status "GitLab token fails" 1 "$check" "$(tree glpat "token glp""at-$(printf 'c%.0s' {1..20})")"
expect_status "AWS key fails" 1 "$check" "$(tree aws "key AK""IA$(printf 'D%.0s' {1..16})")"
expect_status "private key header fails" 1 "$check" "$(tree key "-----BEGIN RSA PRIVATE ""KEY-----")"
expect_status "a token only gitleaks knows fails" 1 "$check" "$(tree slack "token xox""b-1234567890123-1234567890123-abcdefghijklmnopqrstuvwx")"

ip_tree="$(tree allowed "Open http://192.168.""1.20")"
printf 'page.md|private-address|an example address in a networking tutorial\n' >"$ip_tree/.public-safety-allow"
expect_status "allowlisted match passes" 0 "$check" "$ip_tree"
printf 'page.md|lan-domain|wrong pattern name\n' >"$ip_tree/.public-safety-allow"
expect_status "allowlist for another pattern still fails" 1 "$check" "$ip_tree"
printf 'page.md|private-address|\n' >"$ip_tree/.public-safety-allow"
expect_status "allowlist line without a reason is an error" 2 "$check" "$ip_tree"

finish
