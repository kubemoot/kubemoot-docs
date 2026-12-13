#!/usr/bin/env bash
# Tests the shared public-safety scan of kubemoot/release-actions (public-safety.sh, fetched by
# scripts/install-release-actions.sh) with the options this site runs it with, against fixture trees: a clean tree passes; an internal
# name, a 192.168 address, a Harbor robot name, and each token pattern fail; a token only
# gitleaks knows fails; an allowlist entry with a reason lets a match through and one
# without a reason is an error. The fixtures build their secrets at run time, so this file
# holds none.
#   RELEASE_ACTIONS_DIR=DIR GITLEAKS_BIN=PATH scripts/check-public-safety.test.sh
# Both variables are required: a test that cannot run is an error, never a pass.
set -euo pipefail

here="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=scripts/test-lib.sh
. "$here/test-lib.sh"
work="$(mktemp -d)"
trap 'rm -rf "$work"' EXIT
: "${RELEASE_ACTIONS_DIR:?the release-actions checkout (scripts/install-release-actions.sh DIR)}"
: "${GITLEAKS_BIN:?the gitleaks binary (scripts/install-check-tools.sh DIR gitleaks)}"
# The site's options: private addresses are findings in documentation.
check=(env PRIVATE_ADDRESSES=true bash "$RELEASE_ACTIONS_DIR/public-safety/public-safety.sh")

# tree NAME TEXT: a fixture tree whose one page holds TEXT.
tree() {
  mkdir -p "$work/$1"
  printf '%s\n' "$2" >"$work/$1/page.md"
  echo "$work/$1"
}

expect_status "clean tree passes" 0 "${check[@]}" "$(tree clean 'Kubemoot runs on any cluster, see https://kubemoot.org.')"
expect_status "LAN domain fails" 1 "${check[@]}" "$(tree lan "See docs.lan.dijure.""com")"
expect_status "a host of the homelab domain in any case fails" 1 "${check[@]}" "$(tree dijure "See Docs.Dijure""."COM)"
expect_status "Harbor host in capitals fails" 1 "${check[@]}" "$(tree harborcase "Push to HARBOR-home""LAB")"
expect_status "10/8 address fails" 1 "${check[@]}" "$(tree ten "Open http://10.0.""0.5:8080")"
expect_status "172.16/12 address fails" 1 "${check[@]}" "$(tree one72 "Open 172.20.""1.9")"
expect_status "172.32 is public and passes" 0 "${check[@]}" "$(tree one72ok "Open 172.32.1.9")"
expect_status "version numbers pass" 0 "${check[@]}" "$(tree versions "Releases 1.10.0.5 and 3.172.20.1.9")"
expect_status "Harbor host fails" 1 "${check[@]}" "$(tree harbor "Push to harbor-home""lab.example")"
expect_status "192.168 address fails" 1 "${check[@]}" "$(tree ip "Open http://192.168.""1.20")"
expect_status "robot account fails" 1 "${check[@]}" "$(tree robot "Log in as robot\$ci-""push")"
expect_status "GitHub token fails" 1 "${check[@]}" "$(tree ghp "token gh""p_$(printf 'a%.0s' {1..36})")"
expect_status "GitHub fine-grained token fails" 1 "${check[@]}" "$(tree pat "token github_""pat_$(printf 'b%.0s' {1..30})")"
expect_status "GitLab token fails" 1 "${check[@]}" "$(tree glpat "token glp""at-$(printf 'c%.0s' {1..20})")"
expect_status "AWS key fails" 1 "${check[@]}" "$(tree aws "key AK""IA$(printf 'D%.0s' {1..16})")"
expect_status "private key header fails" 1 "${check[@]}" "$(tree key "-----BEGIN RSA PRIVATE ""KEY-----")"
expect_status "a token only gitleaks knows fails" 1 "${check[@]}" "$(tree slack "token xox""b-1234567890123-1234567890123-abcdefghijklmnopqrstuvwx")"

ip_tree="$(tree allowed "Open http://192.168.""1.20")"
printf 'page.md|private-address-192|an example address in a networking tutorial\n' >"$ip_tree/.public-safety-allow"
expect_status "allowlisted match passes" 0 "${check[@]}" "$ip_tree"
printf 'page.md|lan-domain|wrong pattern name\n' >"$ip_tree/.public-safety-allow"
expect_status "allowlist for another pattern still fails" 1 "${check[@]}" "$ip_tree"
printf 'page.md|private-address-192|\n' >"$ip_tree/.public-safety-allow"
expect_status "allowlist line without a reason is an error" 2 "${check[@]}" "$ip_tree"

# Scope: a git repository is scanned for tracked files only; an untracked file is not read.
repo="$work/repo"
mkdir -p "$repo"
git -C "$repo" init -q
printf 'clean page\n' >"$repo/page.md"
git -C "$repo" add page.md
printf 'Open http://192.168.%s\n' "1.20" >"$repo/untracked.md"
expect_status "an untracked file in a repository is not scanned" 0 "${check[@]}" "$repo"
git -C "$repo" add untracked.md
expect_status "a tracked file in a repository is scanned" 1 "${check[@]}" "$repo"

# Outside a repository the excluded directories are skipped only at the root.
mkdir -p "$work/skip/node_modules" "$work/skip/docs/node_modules"
printf 'Open http://192.168.%s\n' "1.20" >"$work/skip/node_modules/x.md"
expect_status "node_modules at the root is skipped" 0 "${check[@]}" "$work/skip"
printf 'Open http://192.168.%s\n' "1.20" >"$work/skip/docs/node_modules/x.md"
expect_status "a nested node_modules is scanned" 1 "${check[@]}" "$work/skip"

expect_status "a missing gitleaks binary fails" 2 env GITLEAKS_BIN=/nonexistent "${check[@]}" "$(tree clean2 'Plain text.')"

finish
