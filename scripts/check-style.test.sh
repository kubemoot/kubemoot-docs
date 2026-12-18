#!/usr/bin/env bash
# Tests scripts/check-style.sh against fixture pages: a clean page passes, each banned
# style (dash, hedge word, brand spelling, "production-grade", "master") fails, a GPU
# mention is only a warning, and code and front matter are skipped. Each Kubemoot rule has a
# failing and a passing fixture in scripts/style-fixtures/.
#   scripts/check-style.test.sh
set -euo pipefail

here="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=scripts/test-lib.sh
. "$here/test-lib.sh"
work="$(mktemp -d)"
trap 'rm -rf "$work"' EXIT

em="$(printf '\xe2\x80\x94')"
en="$(printf '\xe2\x80\x93')"
fence='```'

# page NAME BODY: a page with front matter and a body.
page() {
  mkdir -p "$work/$1"
  printf -- '---\ntitle: Test\n---\n\n%s\n' "$2" >"$work/$1/page.md"
  echo "$work/$1"
}

expect_status "clean page passes" 0 "$here/check-style.sh" "$(page clean 'Kubemoot runs a crew on CrewForge with OpenTofu.')"
expect_status "em dash fails" 1 "$here/check-style.sh" "$(page em "A crew ${em} a team.")"
expect_status "en dash fails" 1 "$here/check-style.sh" "$(page en "Pages 3${en}5.")"
expect_status "hedge word fails" 1 "$here/check-style.sh" "$(page hedge 'Honestly, it works.')"
expect_status "to be honest fails" 1 "$here/check-style.sh" "$(page tbh 'To be honest it works.')"
expect_status "brand crewForge fails" 1 "$here/check-style.sh" "$(page brand 'Open crewForge now.')"
expect_status "brand Crew Forge fails" 1 "$here/check-style.sh" "$(page brand2 'Open Crew Forge now.')"
expect_status "production-grade fails" 1 "$here/check-style.sh" "$(page prod 'The homelab is production-grade.')"
expect_status "master fails" 1 "$here/check-style.sh" "$(page master 'The master node.')"
expect_status "git master reference passes" 0 "$here/check-style.sh" "$(page gitmaster 'Rename git master to main, and the master branch too.')"
# A README is checked like a page (the Makefile and the Short CI pass it beside content).
mkdir -p "$work/readme"
printf '# Repo\n\nA crew %s a team.\n' "$em" >"$work/readme/README.md"
expect_status "a README with an em dash fails" 1 "$here/check-style.sh" "$work/readme/README.md"
expect_status "a README and a page are checked together" 1 "$here/check-style.sh" "$(page together 'A fine page.')" "$work/readme/README.md"
expect_status "GPU is a warning only" 0 "$here/check-style.sh" "$(page gpu 'The GPU is busy.')"
expect_status "code block is skipped" 0 "$here/check-style.sh" "$(page code "${fence}
a ${em} b, honestly
${fence}

Inline \`crewForge ${em}\` is code.")"
mkdir -p "$work/fm"
printf -- '---\ntitle: really %s\n---\n\nPlain text.\n' "$em" >"$work/fm/page.md"
expect_status "front matter is skipped" 0 "$here/check-style.sh" "$work/fm"

# Every Kubemoot rule has a failing and a passing fixture in scripts/style-fixtures/<Rule>/: the
# failing one is flagged by that rule, the passing one is not. @EM@ and @EN@ stand for the dashes.
fixtures="$here/style-fixtures"
check_rule() {
  local rule="$1" kind dir out
  for kind in fail pass; do
    if [[ ! -f "$fixtures/$rule/$kind.md" ]]; then
      echo "FAIL rule $rule has no $kind fixture"
      failures=$((failures + 1))
      return
    fi
  done
  for kind in fail pass; do
    dir="$work/rule-$rule-$kind"
    mkdir -p "$dir"
    sed -e "s/@EM@/${em}/g" -e "s/@EN@/${en}/g" "$fixtures/$rule/$kind.md" >"$dir/page.md"
    out="$("$here/check-style.sh" "$dir" 2>&1)" || true
    if [[ "$kind" == fail ]] && ! grep -q "Kubemoot\.$rule" <<<"$out"; then
      echo "FAIL rule $rule: the failing fixture is not flagged"
      failures=$((failures + 1))
    elif [[ "$kind" == pass ]] && grep -q "Kubemoot\.$rule" <<<"$out"; then
      echo "FAIL rule $rule: the passing fixture is flagged"
      failures=$((failures + 1))
    else
      echo "ok   rule $rule $kind fixture"
    fi
  done
}
for rulefile in "$here/../.vale/styles/Kubemoot/"*.yml; do
  check_rule "$(basename "$rulefile" .yml)"
done

expect_status "the blocking rules fail the check" 1 "$here/check-style.sh" "$fixtures/ThereIs"
expect_status "a judgment rule is a warning only" 0 "$here/check-style.sh" "$fixtures/StackedNouns/fail.md"
expect_status "an adopted rule is a warning only" 0 "$here/check-style.sh" "$(page passive 'The page is written by the crew.')"
expect_status "a path in another directory works" 0 env -C / "$here/check-style.sh" "$work/clean"
expect_status "the adopted packages set no error level" 1 grep -qE '^(Google|Microsoft)\.[A-Za-z]+ *= *error' "$here/../.vale.ini"
expect_status "a missing Vale binary fails" 2 env VALE_BIN=/nonexistent "$here/check-style.sh" "$work/clean"

finish
