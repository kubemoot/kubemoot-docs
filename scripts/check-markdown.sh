#!/usr/bin/env bash
# Lints the Markdown content with markdownlint-cli2 (.markdownlint-cli2.jsonc) and spell
# checks it with cspell (cspell.json and the project word list .cspell/kubemoot-words.txt).
# Both are npm devDependencies pinned in package.json and package-lock.json: run `npm ci`
# first. Both run even when the first fails, so one run shows every finding.
#   scripts/check-markdown.sh [DIR]     (default: content)
set -euo pipefail

root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
dir="$(cd "${1:-$root/content}" && pwd)"
bin="$root/node_modules/.bin"
for tool in markdownlint-cli2 cspell; do
  [[ -x "$bin/$tool" ]] || {
    echo "check-markdown: $tool is not installed; run: npm ci" >&2
    exit 2
  }
done

rc=0
"$bin/markdownlint-cli2" --config "$root/.markdownlint-cli2.jsonc" "$dir/**/*.md" || rc=1
# cspell matches its globs from the working directory, so it runs inside the content directory.
(cd "$dir" && "$bin/cspell" --config "$root/cspell.json" --no-progress --no-summary "**/*.md") || rc=1
if ((rc != 0)); then
  echo "check-markdown: markdown lint or spelling findings (see above); add real project terms to .cspell/kubemoot-words.txt" >&2
fi
exit "$rc"
