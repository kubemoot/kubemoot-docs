#!/usr/bin/env bash
# Tests scripts/extract-commands.sh on small pages: sh, bash and console blocks, continuations,
# prompts, other languages and prose that must be ignored, the not-run opt-out and its errors, the
# placeholder map, a fence that never closes, and the real install and next-steps pages (every
# command they hold is found, in order, and every opt-out carries a reason).
#   scripts/extract-commands.test.sh
set -euo pipefail

here="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=scripts/test-lib.sh
. "$here/test-lib.sh"
work="$(mktemp -d)"
trap 'rm -rf "$work"' EXIT
extract="$here/extract-commands.sh"
tab=$'\t'

# page NAME: writes the page from stdin and prints its path.
page() {
  cat >"$work/$1.md"
  echo "$work/$1.md"
}

# expect_output NAME EXPECTED CMD...: the command's stdout equals EXPECTED.
expect_output() {
  local name="$1" want="$2" got
  shift 2
  got="$("$@" 2>&1)" || true
  expect_status "$name" 0 test "$got" = "$want"
}

p="$(page basic <<'MD'
# A page

```sh
# a comment
kmctl install --plain
curl -fsSL https://example.org | sh -
kubectl get pods \
  -n hello \
  -o wide
echo kubectl not-a-command
```

```bash
  kubectl --context kind-x get crew
```

```text
kmctl in a text block is ignored
```

```console
$ kmctl version
v1.2.3
kubectl in output is ignored
$ kubectl get nodes \
    -o name
```
MD
)"
want="run${tab}${p}:5${tab}kmctl install --plain
run${tab}${p}:7${tab}kubectl get pods -n hello -o wide
run${tab}${p}:14${tab}kubectl --context kind-x get crew
run${tab}${p}:22${tab}kmctl version
run${tab}${p}:25${tab}kubectl get nodes -o name"
expect_output "commands come out in order with continuations joined, console prompts and other blocks handled" "$want" "$extract" "$p"

p="$(page optout <<'MD'
<!-- not-run: ID is the id the previous answer printed -->
```sh
kmctl conversation ask hello "more" --conversation-id ID
```

```sh
kmctl uninstall
```
MD
)"
want="skip${tab}${p}:3${tab}ID is the id the previous answer printed${tab}kmctl conversation ask hello \"more\" --conversation-id ID
run${tab}${p}:7${tab}kmctl uninstall"
expect_output "a not-run comment opts out its block only, and names the reason" "$want" "$extract" "$p"

p="$(page noreason <<'MD'
<!-- not-run -->
```sh
kmctl uninstall
```
MD
)"
expect_status "a not-run comment without a reason is an error" 1 "$extract" "$p"
expect_output "the error names the page and line" "extract-commands: ${p}:1: a not-run comment needs a reason: <!-- not-run: REASON -->" "$extract" "$p"
p="$(page emptyreason <<'MD'
<!-- not-run:   -->
```sh
kmctl uninstall
```
MD
)"
expect_status "a not-run comment with an empty reason is an error" 1 "$extract" "$p"

p="$(page nofence <<'MD'
<!-- not-run: nothing follows -->

```sh
kmctl uninstall
```
MD
)"
expect_status "a not-run comment not right before a fence is an error" 1 "$extract" "$p"
p="$(page atend <<'MD'
text
<!-- not-run: nothing follows -->
MD
)"
expect_status "a not-run comment at the end of the page is an error" 1 "$extract" "$p"
p="$(page nocommand <<'MD'
<!-- not-run: stale -->
```sh
curl -fsSL https://example.org
```
MD
)"
expect_status "a not-run comment on a block with no kmctl or kubectl command is an error" 1 "$extract" "$p"

p="$(page unclosed <<'MD'
```sh
kmctl install
MD
)"
expect_status "a fence that never closes is an error" 1 "$extract" "$p"

p="$(page nested <<'MD'
````md
```sh
kmctl inside-a-longer-fence
```
````

~~~sh
kubectl get ns
~~~
MD
)"
expect_output "a longer fence holds shorter ones, and a tilde fence counts" "run${tab}${p}:8${tab}kubectl get ns" "$extract" "$p"

p="$(page placeholders <<'MD'
```sh
kmctl crew ask CREW "about CREWS" -n CREW_NS
```
MD
)"
printf '# a comment\n\nCREW\thello\nCREW_NS\thello-ns\n' >"$work/map.tsv"
expect_output "a map fills whole-word placeholders only" "run${tab}${p}:2${tab}kmctl crew ask hello \"about CREWS\" -n hello-ns" "$extract" -m "$work/map.tsv" "$p"
printf 'CREW only one field\n' >"$work/bad-map.tsv"
expect_status "a map line without a tab is an error" 1 "$extract" -m "$work/bad-map.tsv" "$p"

expect_status "no pages is a usage error" 2 "$extract"
expect_status "an unreadable page is a run error" 2 "$extract" "$work/missing.md"

# The real pages: the commands the install test runs.
install_page="$here/../content/en/docs/introduction/install.md"
next_page="$here/../content/en/docs/introduction/next-steps.md"
real="$("$extract" -m "$here/doc-command-values.tsv" "$install_page" "$next_page")"
expect_status "the install and next-steps pages hold kmctl and kubectl commands" 0 grep -q "${tab}kmctl --context kind-kubemoot conversation ask hello" <<<"$real"
expect_status "every opt-out on the real pages names its reason" 0 test -z "$(awk -F'\t' '$1 == "skip" && $3 == ""' <<<"$real")"
expect_status "every record is run or skip" 0 test -z "$(awk -F'\t' '$1 != "run" && $1 != "skip"' <<<"$real")"

finish
