#!/usr/bin/env bash
# Tests scripts/check-mount-exclusions.sh with fixture sources and builds: a build whose pages all have a
# source passes (alias redirects and taxonomy pages included); a page with no source, a page built from a
# CLAUDE.md, AGENTS.md or README.md (nested too), a .claude file, a memory/ directory, a Markdown copy of an
# agent file and published content that names one all fail; a missing directory is an error.
#   scripts/check-mount-exclusions.test.sh
set -euo pipefail

here="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=scripts/test-lib.sh
. "$here/test-lib.sh"
work="$(mktemp -d)"
trap 'rm -rf "$work"' EXIT

mkdir -p "$work/content/docs/introduction" "$work/docs/operating" "$work/docs/architecture"
echo x >"$work/content/_index.md"
echo x >"$work/content/docs/introduction/roadmap.md"
echo x >"$work/docs/operating/Install Guide.md"
echo x >"$work/docs/architecture/_index.md"
echo x >"$work/docs/CLAUDE.md"
echo x >"$work/docs/README.md"

# build NAME [PATH...]: a fixture build with a page at each PATH (a file ending in .md or a directory of index.html).
build() {
  local name="$1" path
  shift
  mkdir -p "$work/$name/docs/introduction" "$work/$name/docs/operating/install-guide" "$work/$name/docs/architecture" "$work/$name/categories" "$work/$name/old"
  for p in index.html docs/index.html docs/introduction/roadmap/index.html docs/operating/install-guide/index.html docs/architecture/index.html categories/index.html 404.html; do
    mkdir -p "$(dirname "$work/$name/$p")"
    echo '<html><body>page</body></html>' >"$work/$name/$p"
  done
  echo '<html><meta http-equiv=refresh content="0; url=/docs/"></html>' >"$work/$name/old/index.html"
  for path in "$@"; do
    mkdir -p "$(dirname "$work/$name/$path")"
    echo '<html><body>page</body></html>' >"$work/$name/$path"
  done
  echo "$work/$name"
}
check() { "$here/check-mount-exclusions.sh" "$1" "$work/content" "$work/docs"; }

expect_status "a build whose pages all have a source passes" 0 check "$(build ok)"
expect_status "an unexpected extra page fails" 1 check "$(build extra docs/surprise/index.html)"
expect_status "a page built from the CLAUDE.md fails" 1 check "$(build claude docs/claude/index.html)"
expect_status "a CLAUDE.md page at depth fails" 1 check "$(build deep docs/operating/claude/index.html)"
expect_status "a nested README.md page fails" 1 check "$(build readme docs/operating/readme/index.html)"
expect_status "an AGENTS.md page fails" 1 check "$(build agents docs/agents/index.html)"
expect_status "a .claude file fails" 1 check "$(build dotclaude .claude/settings.json)"
expect_status "a memory directory fails" 1 check "$(build memory docs/memory/notes.txt)"
expect_status "a Markdown copy of an agent file fails" 1 check "$(build mdcopy docs/operating/CLAUDE.md)"
expect_status "a MEMORY.md file fails" 1 check "$(build memorymd docs/MEMORY.md)"
leak="$(build leak)"
echo '<p>see /home/user/.claude/settings.json</p>' >"$leak/docs/introduction/roadmap/index.html"
expect_status "content naming a .claude path fails" 1 check "$leak"
leak2="$(build leak2)"
echo '<p>edit AGENTS.md first</p>' >"$leak2/docs/introduction/roadmap/index.html"
expect_status "content naming AGENTS.md fails" 1 check "$leak2"
leak3="$(build leak3)"
echo '<p>edit MEMORY.md first</p>' >"$leak3/docs/introduction/roadmap/index.html"
expect_status "content naming MEMORY.md fails" 1 check "$leak3"
leak4="$(build leak4)"
echo '<p>edit Memory.md first</p>' >"$leak4/docs/introduction/roadmap/index.html"
expect_status "content naming Memory.md fails" 1 check "$leak4"
leak5="$(build leak5)"
echo '<table><tr><td><code>memory.md</code></td></tr></table> and CLAUDE.md' >"$leak5/docs/introduction/roadmap/index.html"
expect_status "the lower-case memory.md beside CLAUDE.md fails" 1 check "$leak5"
chart="$(build chart)"
echo '<table><tr><td><code>memory.md</code></td><td>turn</td></tr></table>' >"$chart/docs/introduction/roadmap/index.html"
expect_status "the lower-case prompt file memory.md in a table passes" 0 check "$chart"
prose="$(build prose)"
echo '<a href="/edit/docs/concepts/crews-and-agents.md">edit</a>' >"$prose/docs/introduction/roadmap/index.html"
expect_status "a file name that merely ends in agents.md passes" 0 check "$prose"
expect_status "a directory that is no build is an error" 2 check "$work/none"

finish
