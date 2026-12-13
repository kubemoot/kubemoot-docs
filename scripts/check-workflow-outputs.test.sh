#!/usr/bin/env bash
# Lints the workflows: a step output must not be written from a command substitution of this
# repository's scripts on the same line (echo "x=$(scripts/y.sh)" >> "$GITHUB_OUTPUT"), because the
# substitution's exit status is lost and a failed script writes an empty output. Capture it first
# (c="$(scripts/y.sh)"), so the failure fails the step. Also proves the linter on fixture lines.
#   scripts/check-workflow-outputs.test.sh
# shellcheck disable=SC2016 # the fixture lines hold literal $( ) text
set -euo pipefail

here="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=scripts/test-lib.sh
. "$here/test-lib.sh"
work="$(mktemp -d)"
trap 'rm -rf "$work"' EXIT

# masked FILE...: the lines that write an output from a substitution of a repository script.
masked() { grep -nE '\$\((\./)?scripts/[^)]*\).*GITHUB_OUTPUT' "$@"; }

printf 'run: echo "candidate=$(scripts/resolve.sh "${SHA}")" >> "$GITHUB_OUTPUT"\n' >"$work/bad.yaml"
printf 'run: |\n  c="$(scripts/resolve.sh "${SHA}")"\n  echo "candidate=${c}" >> "$GITHUB_OUTPUT"\n' >"$work/good.yaml"
expect_status "the linter finds a masked exit status" 0 masked "$work/bad.yaml"
expect_status "the linter passes a captured output" 1 masked "$work/good.yaml"
expect_status "no workflow masks a script's exit status" 1 masked "$here"/../.github/workflows/*.yaml

finish
