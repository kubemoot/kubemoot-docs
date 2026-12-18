#!/usr/bin/env bash
# Checks the built site against an allowlist of its sources. A page is expected only when a Markdown source
# makes it: the site's own content/en, and the component docs mounted from ../kubemoot/docs (the repository
# files CLAUDE.md, AGENTS.md and README.md are never documentation, at any depth). The check fails on
#   - a page under PUBLIC_DIR (HTML, or a Markdown copy) with no expected source, and
#   - a path under PUBLIC_DIR, or a file's content, that names an agent or memory file: CLAUDE.md, AGENTS.md,
#     MEMORY.md, .claude, or a memory/ directory (a path only), compared without case; the one exception is
#     the lower-case name memory.md in content, a prompt file the operator chart ships.
# Alias redirect pages, the generated taxonomy pages and 404.html are not pages of a source.
#   scripts/check-mount-exclusions.sh PUBLIC_DIR [CONTENT_DIR [DOCS_DIR]]
# Exit: 0 every page has a source and no agent file is published, 1 one is published, 2 a run error.
set -euo pipefail

root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
public="${1:?usage: check-mount-exclusions.sh PUBLIC_DIR [CONTENT_DIR [DOCS_DIR]]}"
content="${2:-$root/content/en}"
docs="${3:-$root/../kubemoot/docs}"
for dir in "$public" "$content" "$docs"; do
  [[ -d "$dir" ]] || { echo "check-mount-exclusions: ${dir} is not a directory" >&2; exit 2; }
done
fail=0
complain() { echo "check-mount-exclusions: $*" >&2; fail=1; }

# slug PATH: the URL path Hugo gives a source path (lower case, spaces as hyphens).
slug() { tr '[:upper:] ' '[:lower:]-' <<<"$1"; }

expected="$(mktemp)"
trap 'rm -f "$expected"' EXIT
# add_sources DIR PREFIX: the page directory of every Markdown source under DIR, with its ancestors.
add_sources() {
  local dir="$1" prefix="$2" file rel page
  while IFS= read -r -d '' file; do
    rel="${file#"$dir"/}"
    case "$(basename "$rel" | tr '[:upper:]' '[:lower:]')" in claude.md | agents.md | readme.md) continue ;; esac
    page="${rel%.md}"
    page="${page%/_index}"
    page="${page%/index}"
    [[ "$page" == "_index" || "$page" == "index" ]] && page=""
    page="$(slug "${prefix}${page}")"
    while [[ -n "$page" ]]; do
      echo "$page"
      [[ "$page" == */* ]] && page="${page%/*}" || page=""
    done
    echo ""
  done < <(find "$dir" -type f -name '*.md' -print0)
}
{
  add_sources "$content" ""
  add_sources "$docs" "docs/"
  echo docs
} | sort -u >"$expected"

# The paths and contents that name an agent or memory file.
while IFS= read -r -d '' file; do
  rel="${file#"$public"/}"
  if grep -qiE '(^|/)(claude\.md|agents\.md|memory\.md|\.claude|memory)(/|$)' <<<"$rel"; then
    complain "published path names an agent or memory file: ${rel}"
  fi
done < <(find "$public" -mindepth 1 -print0)
# The lower-case name memory.md is a prompt file the operator chart ships (documented in a table of its
# files); the agent memory file is MEMORY.md, which stays refused in every other case.
mapfile -t named < <(grep -rlP '(?<![\w.-])(?!memory\.md)(?i:claude|agents|memory)\.md(?![\w-])|(?i:(?<![\w])\.claude(?![\w-]))' "$public" || true)
for file in "${named[@]}"; do complain "published content names an agent or memory file: ${file#"$public"/}"; done

# Every page needs a source.
while IFS= read -r -d '' file; do
  rel="${file#"$public"/}"
  case "$rel" in 404.html | categories/* | tags/*) continue ;; esac
  grep -qi 'http-equiv=\(refresh\|"refresh"\)' "$file" 2>/dev/null && continue
  page="${rel%/index.html}"
  page="${page%.html}"
  page="${page%.md}"
  [[ "$page" == "index" || "$page" == "index.html" ]] && page=""
  [[ "$page" == */print ]] && page="${page%/print}"
  grep -qxF -- "$page" "$expected" || complain "published page has no Markdown source: ${rel}"
done < <(find "$public" -type f \( -name '*.html' -o -name '*.md' \) -print0)

((fail == 0)) || exit 1
echo "check-mount-exclusions: every published page has a source and no agent or memory file is published"
