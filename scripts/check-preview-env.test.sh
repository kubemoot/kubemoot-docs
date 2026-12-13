#!/usr/bin/env bash
# Tests scripts/check-preview-env.sh on fixture workflows: the address in the workflow env, in a job
# env, or used by a job with no mask step, or before it, fails; a mask step first and step-level
# env after it pass; and the repository's own workflows pass.
#   scripts/check-preview-env.test.sh
set -euo pipefail

here="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=scripts/test-lib.sh
. "$here/test-lib.sh"
work="$(mktemp -d)"
trap 'rm -rf "$work"' EXIT

# wf NAME WORKFLOW_ENV JOB_ENV FIRST_STEP: a workflow with one job; empty arguments leave a part out.
# shellcheck disable=SC2016
mask='      - name: Mask the preview address
        env:
          PREVIEW_URL: ${{ vars.PREVIEW_URL }}
        run: echo "::add-mask::${PREVIEW_URL}"'
# shellcheck disable=SC2016
use='      - name: Use it
        env:
          PREVIEW_URL: ${{ vars.PREVIEW_URL }}
        run: echo go'
# shellcheck disable=SC2016
wf() {
  {
    printf 'name: t\non:\n  workflow_dispatch:\n'
    [[ -z "$2" ]] || printf 'env:\n  PREVIEW_URL: ${{ vars.PREVIEW_URL }}\n'
    printf 'jobs:\n  a:\n    runs-on: x\n'
    [[ -z "$3" ]] || printf '    env:\n      PREVIEW_URL: ${{ vars.PREVIEW_URL }}\n'
    printf '    steps:\n%s\n' "$4"
  } >"$work/$1.yaml"
  echo "$work/$1.yaml"
}

expect_status "a mask step first, then step-level env, passes" 0 "$here/check-preview-env.sh" "$(wf good "" "" "$mask
$use")"
expect_status "the address in the workflow env fails" 1 "$here/check-preview-env.sh" "$(wf wfenv x "" "$mask")"
expect_status "the address in a job env fails" 1 "$here/check-preview-env.sh" "$(wf jobenv "" x "$mask")"
expect_status "a job that uses the address with no mask step fails" 1 "$here/check-preview-env.sh" "$(wf nomask "" "" "$use")"
expect_status "a use before the mask step fails" 1 "$here/check-preview-env.sh" "$(wf early "" "" "$use
$mask")"
expect_status "a workflow that never mentions the address passes" 0 "$here/check-preview-env.sh" "$(wf none "" "" '      - run: echo hi')"
expect_status "an unreadable workflow is an error" 2 "$here/check-preview-env.sh" "$work/nowhere.yaml"
expect_status "the repository's workflows pass" 0 "$here/check-preview-env.sh"

finish
