#!/usr/bin/env bash
# Tests check-docs-review-policy.sh on a healthy base tree and on trees that are the base plus one change.
# Each change breaks one case of kubemoot's architecture/adl/docs.adl; the check must fail that case and no
# other, and pass the base and the near misses that the rules allow.
#   scripts/check-docs-review-policy.test.sh
# shellcheck disable=SC2016
set -euo pipefail

here="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=scripts/test-lib.sh
. "$here/test-lib.sh"
work="$(mktemp -d)"
trap 'rm -rf "$work"' EXIT
check="$here/check-docs-review-policy.sh"
sec="secrets"

# make_base DIR: the smallest healthy tree: a Staging workflow whose docs-review job is advisory and holds no
# secret, a door client that reads the pod's own token, a style of two rules with both fixtures, and the test loop.
make_base() {
  local d="$1"
  mkdir -p "$d/.github/workflows" "$d/scripts/docs-review" "$d/.vale/styles/Kubemoot" "$d/scripts/style-fixtures/Dashes" "$d/scripts/style-fixtures/Hedges"
  cat >"$d/.github/workflows/staging.yaml" <<'YAML'
name: Staging
on: workflow_dispatch
permissions:
  contents: read
jobs:
  plan:
    runs-on: ubuntu-latest
    steps:
      - run: echo plan
  docs-review:
    needs: plan
    runs-on: homelab-runners
    permissions:
      contents: read
    env:
      SITE_LABEL: the preview
    steps:
      - name: Mask
        run: |
          [ -n "${PREVIEW_URL}" ] || { echo "::error::PREVIEW_URL is not set"; exit 1; }
          echo "::add-mask::${PREVIEW_URL}"
      - uses: actions/checkout@0000000000000000000000000000000000000000
        with:
          persist-credentials: false
      - name: Ask
        run: scripts/docs-review/review.sh --out docs-review-findings
      - uses: actions/upload-artifact@0000000000000000000000000000000000000000
        with:
          name: docs-review-findings
          path: docs-review-findings
  record:
    needs: [plan]
    runs-on: ubuntu-latest
    steps:
      - run: echo record
YAML
  printf '%s\n' '#!/usr/bin/env bash' 'token_file="${DOCS_REVIEW_TOKEN_FILE:-/var/run/secrets/kubernetes.io/serviceaccount/token}"' >"$d/scripts/docs-review/door-client.sh"
  : >"$d/.vale/styles/Kubemoot/Dashes.yml"
  : >"$d/.vale/styles/Kubemoot/Hedges.yml"
  for r in Dashes Hedges; do
    printf 'bad\n' >"$d/scripts/style-fixtures/$r/fail.md"
    printf 'good\n' >"$d/scripts/style-fixtures/$r/pass.md"
  done
  printf '%s\n' 'for rulefile in "$here/../.vale/styles/Kubemoot/"*.yml; do' '  check_rule "$rulefile"' 'done' >"$d/scripts/check-style.test.sh"
}

# tree NAME: a copy of the base for one case, printed as its path.
tree() {
  mkdir -p "$work/$1"
  cp -a "$work/base/." "$work/$1/"
  echo "$work/$1"
}
yedit() { yq -i "$2" "$1/.github/workflows/staging.yaml"; }

# only_case NAME ID...: the check fails the tree, and every failure it prints names one of the ids.
only_case() {
  local name="$1" out lines matching id pattern=""
  shift
  for id in "$@"; do pattern="${pattern:+${pattern}|}${id}"; done
  out="$("$check" "$work/$name" 2>&1)" && { echo "FAIL $name: the check passed a tree that breaks $*"; failures=$((failures + 1)); return; }
  lines="$(grep -c '^docs-review-policy: ' <<<"$out" || true)"
  matching="$(grep -cE "^docs-review-policy: (${pattern}):" <<<"$out" || true)"
  if ((lines == 0 || lines != matching)); then
    echo "FAIL $name: expected only $*"
    printf '  %s\n' "${out//$'\n'/$'\n  '}"
    failures=$((failures + 1))
  else
    echo "ok   $name fails $*"
  fi
}

make_base "$work/base"
expect_status "the healthy base passes" 0 "$check" "$work/base"

# docs-prose-review-is-advisory
t="$(tree advisory-record-needs)"; yedit "$t" '.jobs.record.needs += ["docs-review"]'
only_case advisory-record-needs docs-prose-review-is-advisory/job-in-record-needs
t="$(tree advisory-exit)"; yedit "$t" '.jobs.docs-review.steps += [{"run": "grep -q finding f || exit 1"}]'
only_case advisory-exit docs-prose-review-is-advisory/step-exits-non-zero
t="$(tree advisory-exit-var)"; yedit "$t" '.jobs.docs-review.steps += [{"run": "scripts/x.sh; rc=$?; exit $rc"}]'
only_case advisory-exit-var docs-prose-review-is-advisory/step-exits-non-zero
t="$(tree advisory-exit-quoted)"; yedit "$t" '.jobs.docs-review.steps += [{"run": "scripts/x.sh; exit \"${CODE}\""}]'
only_case advisory-exit-quoted docs-prose-review-is-advisory/step-exits-non-zero
t="$(tree advisory-or-exit)"; yedit "$t" '.jobs.docs-review.steps += [{"run": "scripts/x.sh || exit"}]'
only_case advisory-or-exit docs-prose-review-is-advisory/step-exits-non-zero
t="$(tree advisory-false)"; yedit "$t" '.jobs.docs-review.steps += [{"run": "echo checking\nfalse"}]'
only_case advisory-false docs-prose-review-is-advisory/step-exits-non-zero
t="$(tree advisory-return)"; yedit "$t" '.jobs.docs-review.steps += [{"run": "check() { return 2; }; check"}]'
only_case advisory-return docs-prose-review-is-advisory/step-exits-non-zero
t="$(tree advisory-artifact-read)"; yedit "$t" '.jobs.record.steps += [{"uses": "actions/download-artifact@0000000000000000000000000000000000000000", "with": {"name": "docs-review-findings"}}]'
only_case advisory-artifact-read docs-prose-review-is-advisory/output-read-elsewhere
t="$(tree advisory-result-read)"; yedit "$t" '.jobs.record.steps += [{"run": "echo ${{ needs.docs-review.result }}"}]'
only_case advisory-result-read docs-prose-review-is-advisory/output-read-elsewhere
t="$(tree advisory-annotation)"; yedit "$t" '.jobs.docs-review.steps += [{"run": "echo \"::warning::a finding\""}]'
only_case advisory-annotation docs-prose-review-is-advisory/findings-posted
t="$(tree advisory-comment)"; yedit "$t" '.jobs.docs-review.steps += [{"run": "gh pr comment 1 --body-file summary.md"}]'
only_case advisory-comment docs-prose-review-is-advisory/findings-posted
t="$(tree advisory-status)"; yedit "$t" '.jobs.docs-review.permissions.statuses = "write"'
only_case advisory-status docs-prose-review-is-advisory/findings-posted
t="$(tree advisory-no-job)"; yedit "$t" 'del(.jobs.docs-review)'
only_case advisory-no-job docs-prose-review-is-advisory/nothing-read docs-review-holds-no-secret/nothing-read

# Near misses the rules allow: a clean exit, the checkout's persist-credentials, a secret in another job, a
# comment in the job's own words.
t="$(tree near-miss)"
yedit "$t" '.jobs.docs-review.steps += [{"run": "echo done; exit 0"}, {"run": "scripts/x.sh || exit 0"}, {"run": "echo falsehood; echo a_false_b"}]'
yedit "$t" ".jobs.record.steps += [{\"run\": \"echo\", \"env\": {\"ANOTHER\": \"\${{ ${sec}.OTHER }}\"}}]"
yedit "$t" '.jobs.docs-review.steps += [{"name": "A comment about the review", "run": "echo reviewing"}]'
expect_status "a clean exit, a secret in another job and a persist-credentials key pass" 0 "$check" "$t"

# docs-review-holds-no-secret
t="$(tree secret-reference)"; yedit "$t" ".jobs.docs-review.steps += [{\"run\": \"echo\", \"env\": {\"X\": \"\${{ ${sec}.SOMETHING }}\"}}]"
only_case secret-reference docs-review-holds-no-secret/secrets-reference-in-job
t="$(tree secret-bracket)"; yedit "$t" ".jobs.docs-review.steps += [{\"run\": \"echo\", \"env\": {\"X\": \"\${{ ${sec}['SOMETHING'] }}\"}}]"
only_case secret-bracket docs-review-holds-no-secret/secrets-reference-in-job
t="$(tree stored-key)"; yedit "$t" '.jobs.docs-review.env.DOCS_REVIEW_API_KEY = "x"'
only_case stored-key docs-review-holds-no-secret/stored-credential-in-job
t="$(tree stored-token-with)"; yedit "$t" '.jobs.docs-review.steps += [{"uses": "actions/checkout@0000000000000000000000000000000000000000", "with": {"token": "x"}}]'
only_case stored-token-with docs-review-holds-no-secret/stored-credential-in-job
t="$(tree own-token)"; printf '%s\n' '#!/usr/bin/env bash' 'token_file="${DOCS_REVIEW_TOKEN_FILE:?}"' >"$t/scripts/docs-review/door-client.sh"
only_case own-token docs-review-holds-no-secret/own-service-account-token

# prose-rules-have-fixtures
t="$(tree no-failing)"; rm "$t/scripts/style-fixtures/Hedges/fail.md"
only_case no-failing prose-rules-have-fixtures/no-failing-fixture
t="$(tree empty-failing)"; : >"$t/scripts/style-fixtures/Hedges/fail.md"
only_case empty-failing prose-rules-have-fixtures/no-failing-fixture
t="$(tree no-passing)"; rm "$t/scripts/style-fixtures/Dashes/pass.md"
only_case no-passing prose-rules-have-fixtures/no-passing-fixture
t="$(tree new-rule)"; : >"$t/.vale/styles/Kubemoot/NewRule.yml"
only_case new-rule prose-rules-have-fixtures/no-failing-fixture prose-rules-have-fixtures/no-passing-fixture
t="$(tree test-skips)"; printf '%s\n' '# the loop is gone' >"$t/scripts/check-style.test.sh"
only_case test-skips prose-rules-have-fixtures/test-skips-rules
t="$(tree no-rules)"; rm "$t"/.vale/styles/Kubemoot/*.yml
only_case no-rules prose-rules-have-fixtures/nothing-read

# Usage and a tree with no workflow.
expect_status "a missing directory is a usage error" 2 "$check" "$work/none"
mkdir -p "$work/empty"
expect_status "a tree with no workflow fails with nothing read" 1 "$check" "$work/empty"

finish
