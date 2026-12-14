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
kubectl kmoot install --plain
curl -fsSL https://example.org | sh -
kubectl get pods \
  -n hello \
  -o wide
echo hello
```

```bash
  kubectl --context kind-x get crew
```

```text
kubectl in a text block is ignored
```

```console
$ kubectl kmoot version
v1.2.3
kubectl in output is ignored
$ kubectl get nodes \
    -o name
```
MD
)"
want="run${tab}${p}:5${tab}kubectl kmoot install --plain
run${tab}${p}:7${tab}kubectl get pods -n hello -o wide
run${tab}${p}:14${tab}kubectl --context kind-x get crew
run${tab}${p}:22${tab}kubectl kmoot version
run${tab}${p}:25${tab}kubectl get nodes -o name"
expect_output "commands come out in order with continuations joined, console prompts and other blocks handled" "$want" "$extract" "$p"

p="$(page optout <<'MD'
<!-- not-run: ID is the id the previous answer printed -->
```sh
kubectl kmoot conversation ask hello "more" --conversation-id ID
```

```sh
kubectl kmoot uninstall
```
MD
)"
want="skip${tab}${p}:3${tab}ID is the id the previous answer printed${tab}kubectl kmoot conversation ask hello \"more\" --conversation-id ID
run${tab}${p}:7${tab}kubectl kmoot uninstall"
expect_output "a not-run comment opts out its block only, and names the reason" "$want" "$extract" "$p"

p="$(page noreason <<'MD'
<!-- not-run -->
```sh
kubectl kmoot uninstall
```
MD
)"
expect_status "a not-run comment without a reason is an error" 1 "$extract" "$p"
expect_output "the error names the page and line" "extract-commands: ${p}:1: a not-run comment needs a reason: <!-- not-run: REASON -->" "$extract" "$p"
p="$(page emptyreason <<'MD'
<!-- not-run:   -->
```sh
kubectl kmoot uninstall
```
MD
)"
expect_status "a not-run comment with an empty reason is an error" 1 "$extract" "$p"

p="$(page nofence <<'MD'
<!-- not-run: nothing follows -->

```sh
kubectl kmoot uninstall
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
expect_status "a not-run comment on a block with no kubectl command is an error" 1 "$extract" "$p"

p="$(page unclosed <<'MD'
```sh
kubectl kmoot install
MD
)"
expect_status "a fence that never closes is an error" 1 "$extract" "$p"

p="$(page nested <<'MD'
````text
```sh
kubectl kmoot inside-a-longer-fence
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
kubectl kmoot crew ask CREW "about crews" -n CREW_NS
```
MD
)"
printf '# a comment\n\nCREW\thello\nCREW_NS\thello-ns\n' >"$work/map.tsv"
expect_output "a map fills whole-word placeholders only" "run${tab}${p}:2${tab}kubectl kmoot crew ask hello \"about crews\" -n hello-ns" "$extract" -m "$work/map.tsv" "$p"
printf 'CREW only one field\n' >"$work/bad-map.tsv"
expect_status "a map line without a tab is an error" 1 "$extract" -m "$work/bad-map.tsv" "$p"

expect_output "a leftover placeholder after the map is an error" "extract-commands: ${p}:2: a placeholder in a command to run (a <...> or ALLCAPS word): fill it from the map file, or mark the block not-run: kubectl kmoot crew ask CREW \"about crews\" -n hello-ns" "$extract" -m <(printf 'CREW_NS\thello-ns\n') "$p"

# bad_page NAME WHY BODY: a page whose block holds BODY (a fence line of its own language first) fails with WHY.
bad_page() {
  local file
  file="$(page "$1" <<<"$3")"
  expect_status "$2" 1 "$extract" "$file"
}
fence='```'
bad_page nolang "a command in a fence with no language is an error" "${fence}
kubectl get pods
${fence}"
bad_page powershell "a command in a fence with an unknown language is an error" "${fence}powershell
kubectl get pods
${fence}"
bad_page zsh "a command with a prompt in a fence with an unknown language is an error" "${fence}zsh
\$ kubectl get pods
${fence}"
bad_page prompt "a prompt line in a sh block is an error" "${fence}sh
\$ kubectl get pods
${fence}"
bad_page env "a command behind an environment assignment is an error" "${fence}sh
FOO=1 kubectl get pods
${fence}"
bad_page sudo "a command behind sudo is an error" "${fence}bash
sudo kubectl kmoot uninstall --yes
${fence}"
bad_page consoleenv "a console command behind an environment assignment is an error" "${fence}console
\$ FOO=1 kubectl get pods
${fence}"
bad_page stale "a not-run comment on a block with no command is an error in any language" "<!-- not-run: stale -->
${fence}yaml
kind: Pod
${fence}"
bad_page tabreason "a tab in a not-run reason is an error" "<!-- not-run: a${tab}b -->
${fence}sh
kubectl kmoot uninstall
${fence}"
bad_page placeholder "a <...> placeholder in a command to run is an error" "${fence}sh
kubectl kmoot crew delete <name>
${fence}"
bad_page caps "an ALLCAPS placeholder in a command to run is an error" "${fence}sh
kubectl kmoot crew delete NAME
${fence}"
while IFS= read -r meta; do
  bad_page "meta" "a shell metacharacter is an error: ${meta}" "${fence}sh
${meta}
${fence}"
done <<'METAS'
kubectl get pods; rm -rf /
kubectl get pods && echo x
kubectl get pods | sh
kubectl get $(id)
kubectl get `id`
kubectl get pods > /tmp/x
kubectl get pods < /etc/passwd
kubectl get pods &
kubectl get ${HOME}
kubectl get (x)
METAS
p="$(page okcases <<MD
\`\`\`sh
# paths and quotes are fine
chmod +x ~/.local/bin/kind ~/.local/bin/kubectl
kubectl get crew hello -o jsonpath='{.metadata.annotations.kubemoot\\.ai/example-questions}'
kubectl kmoot ask hello 'Why is the sky blue?' -n hello
\`\`\`

\`\`\`text
kubectl in an output block is ignored
\`\`\`

<!-- not-run: shown only -->
\`\`\`zsh
\$ kubectl get pods
\`\`\`

<!-- not-run: placeholder <name> -->
\`\`\`sh
kubectl kmoot crew delete <name>; echo NAME
\`\`\`
MD
)"
expect_status "paths, quotes, data blocks and opted-out blocks of any language pass" 0 "$extract" "$p"
out="$("$extract" "$p")"
expect_status "the opted-out blocks are listed as skips" 0 test "$(grep -c '^skip' <<<"$out")" = 2
expect_status "no command is run twice or lost" 0 test "$(grep -c '^run' <<<"$out")" = 2

expect_status "no pages is a usage error" 2 "$extract"
expect_status "an unreadable page is a run error" 2 "$extract" "$work/missing.md"

# The real pages: the commands the install test runs.
install_page="$here/../content/en/docs/introduction/install.md"
next_page="$here/../content/en/docs/introduction/next-steps.md"
real="$("$extract" -m "$here/doc-command-values.tsv" "$install_page" "$next_page")"
expect_status "the install and next-steps pages hold kubectl commands" 0 grep -q "${tab}kubectl kmoot --context kind-kubemoot conversation ask hello" <<<"$real"
expect_status "every opt-out on the real pages names its reason" 0 test -z "$(awk -F'\t' '$1 == "skip" && $3 == ""' <<<"$real")"
expect_status "every record is run or skip" 0 test -z "$(awk -F'\t' '$1 != "run" && $1 != "skip"' <<<"$real")"

finish
