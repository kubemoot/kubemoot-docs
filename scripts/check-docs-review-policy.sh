#!/usr/bin/env bash
# Checks the rules of the docs review that kubemoot's architecture/adl/docs.adl states and kubemoot-docs
# holds the evidence for (CHECKED IN kubemoot-docs): the Staging workflow's docs-review job is advisory and
# holds no secret, and every Vale rule of the Kubemoot style has a failing and a passing fixture. Each
# failure names the rule and the case, as the architecture checks do.
#   scripts/check-docs-review-policy.sh [ROOT]     (default: the repository)
# Needs yq (v4) and jq. Exit: 0 holds, 1 a rule is broken, 2 usage or a missing tool.
# shellcheck disable=SC2016
set -euo pipefail

here="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
root="${1:-$(cd "$here/.." && pwd)}"
workflow="$root/.github/workflows/staging.yaml"
[[ -d "$root" ]] || { echo "usage: check-docs-review-policy.sh [ROOT]" >&2; exit 2; }
for tool in yq jq; do command -v "$tool" >/dev/null || { echo "check-docs-review-policy: $tool is required" >&2; exit 2; }; done

failures=0
fail() { echo "docs-review-policy: $1: $2" >&2; failures=$((failures + 1)); }

advisory="docs-prose-review-is-advisory"
nosecret="docs-review-holds-no-secret"
fixtures="prose-rules-have-fixtures"
job_name="docs-review"

# wf: the Staging workflow as JSON; empty when the file is missing.
wf=""
[[ -f "$workflow" ]] && wf="$(yq -o=json '.' "$workflow")"

# q JQ_PROGRAM: runs a jq program over the workflow with the job's name bound.
q() { jq -r --arg job "$job_name" "$1" <<<"$wf"; }

check_advisory() {
  local out
  out="$(q '(.jobs.record.needs // []) | (if type == "string" then [.] else . end) | index($job) // empty')"
  [[ -z "$out" ]] || fail "$advisory/job-in-record-needs" "the docs review job is among the needs of the record job, so it reaches the verdict"
  out="$(q '[.jobs[$job].steps[] | select((.run // "") | test("add-mask") | not) | .run // empty | select(test("exit +[1-9]|exit +\"?[$]|[|][|] *exit( *$| *[;&)}])|(^|[\n;&|({]) *false *($|[\n;&|)}])|return +[1-9]"))] | length')"
  [[ "$out" == 0 ]] || fail "$advisory/step-exits-non-zero" "a step of the docs review job ends the run with a non-zero exit"
  out="$(q '[.jobs | to_entries[] | select(.key != $job) | select(tostring | test("needs\\." + $job + "|docs-review-findings"))] | length')"
  [[ "$out" == 0 ]] || fail "$advisory/output-read-elsewhere" "another job reads the docs review job's result or its findings artifact"
  out="$(q '[.jobs[$job].steps[] | select((.run // "") | test("add-mask") | not) | ((.run // "") + (.uses // "")) | select(test("::(error|warning|notice)|gh pr (comment|review)|gh api|issues/comments|-comment@"))] | length')"
  [[ "$out" == 0 ]] || fail "$advisory/findings-posted" "a step of the docs review job writes an annotation, a pull request comment or a commit status"
  out="$(q '.jobs[$job].permissions // {} | to_entries | map(select(.key != "contents" or .value != "read")) | length')"
  [[ "$out" == 0 ]] || fail "$advisory/findings-posted" "the docs review job holds a permission beyond contents: read, so it could post what it finds"
}

check_no_secret() {
  local out
  out="$(q '.jobs[$job] | tostring | test("secrets[.\\[]")')"
  [[ "$out" == false ]] || fail "$nosecret/secrets-reference-in-job" "the docs review job references the secrets context"
  out="$(q '[.jobs[$job] | (.env // {}), (.steps[] | (.env // {}), (.with // {})) | keys[] | select(. != "persist-credentials") | select(test("token|key|password|secret|credential"; "i"))] | length')"
  [[ "$out" == 0 ]] || fail "$nosecret/stored-credential-in-job" "the docs review job passes a variable that names a token, a key, a password or a secret"
  grep -q '/var/run/secrets/kubernetes.io/serviceaccount/token' "$root/scripts/docs-review/door-client.sh" 2>/dev/null \
    || fail "$nosecret/own-service-account-token" "the door client does not read the pod's own ServiceAccount token by default"
}

check_workflow() {
  if [[ -z "$wf" || "$(q '.jobs[$job] // empty | type')" != object ]]; then
    fail "$advisory/nothing-read" "the Staging workflow has no docs-review job, so nothing was checked"
    fail "$nosecret/nothing-read" "the Staging workflow has no docs-review job, so nothing was checked"
    return
  fi
  check_advisory
  check_no_secret
}

# Every rule of the style has a failing and a passing fixture, and the style's test loops over the rule files.
check_fixtures() {
  local rules=("$root"/.vale/styles/Kubemoot/*.yml) rule name
  if [[ ! -e "${rules[0]}" ]]; then
    fail "$fixtures/nothing-read" "the Kubemoot style holds no rule file, so nothing was checked"
    return
  fi
  for rule in "${rules[@]}"; do
    name="$(basename "$rule" .yml)"
    [[ -s "$root/scripts/style-fixtures/$name/fail.md" ]] || fail "$fixtures/no-failing-fixture" "the rule $name has no failing fixture"
    [[ -s "$root/scripts/style-fixtures/$name/pass.md" ]] || fail "$fixtures/no-passing-fixture" "the rule $name has no passing fixture"
  done
  grep -q 'styles/Kubemoot/"\?\*\.yml' "$root/scripts/check-style.test.sh" 2>/dev/null \
    || fail "$fixtures/test-skips-rules" "the style test no longer loops over every rule file of the style"
}

check_workflow
check_fixtures
((failures == 0)) || exit 1
echo "docs-review-policy: the docs review job is advisory and holds no secret, and every style rule has its fixtures"
