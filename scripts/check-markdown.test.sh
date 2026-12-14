#!/usr/bin/env bash
# Tests scripts/check-markdown.sh against fixture pages: a clean page passes, a markdown
# lint finding (a heading level that jumps) fails, a misspelled word fails, a word from the
# project list passes, and a misspelling inside a code block or a URL is ignored. Needs
# `npm ci` first, like check-markdown.sh.
#   scripts/check-markdown.test.sh
set -euo pipefail

here="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=scripts/test-lib.sh
. "$here/test-lib.sh"
work="$(mktemp -d)"
trap 'rm -rf "$work"' EXIT
fence='```'

# page NAME BODY: a directory with one page, printed.
page() {
  mkdir -p "$work/$1"
  printf -- '---\ntitle: Test\n---\n\n%s\n' "$2" >"$work/$1/page.md"
  echo "$work/$1"
}

expect_status "clean page passes" 0 "$here/check-markdown.sh" "$(page clean $'## Install\n\nRun kubectl kmoot on a kubeconfig.')"
expect_status "heading level jump fails" 1 "$here/check-markdown.sh" "$(page heading $'# One\n\n### Three\n\nText.')"
expect_status "misspelled word fails" 1 "$here/check-markdown.sh" "$(page typo $'## Install\n\nThe zxqvtl is broken.')"
expect_status "project word passes" 0 "$here/check-markdown.sh" "$(page word $'## Install\n\nOllama and kagent.')"
expect_status "code and URL are not spell checked" 0 "$here/check-markdown.sh" "$(page code "## Install

${fence}text
zxqvtl --flag
${fence}

Run \`zxqvtlx\` or see <https://example.org/zxqvtly>.")"
mkdir -p "$work/no-tools"
expect_status "missing tools exit 2" 2 env MARKDOWN_TOOLS_DIR="$work/no-tools" "$here/check-markdown.sh" "$work/clean"

finish
