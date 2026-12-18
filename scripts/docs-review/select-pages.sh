#!/usr/bin/env bash
# Selects the pages the docs review reads: the pages that changed since the last final docs release
# tag (docs-vX.Y.Z; a candidate docs-vX.Y.Z-rc.N is never the base). One tab-separated line each:
#   review     URLPATH  SOURCE   a page to review (added, changed, or renamed with changes)
#   deleted    URLPATH  SOURCE   a page the release removed (reported, never read)
#   unchanged  URLPATH  SOURCE   a page that was only renamed (reported, never read)
#   note       -        TEXT     something the summary should say (no final tag, no component docs)
# The site's own pages are content/en in this checkout. The component docs (the kubemoot repository's
# docs/, mounted by hugo.toml at /docs/) are read from a clone given with --component-repo: the range is
# the kubemoot commit each docs tag was built from, which the tag's message records ("Built with kubemoot
# docs @ SHA"). With no final tag every page is reviewed.
#   scripts/docs-review/select-pages.sh [--repo DIR] [--candidate COMMIT] [--component-repo DIR]
# Exit: 0 always for a selection (an empty one included), 2 usage.
set -euo pipefail

repo=.
candidate=""
component=""
while (($# > 0)); do
  case "$1" in
    --repo) repo="${2:?--repo needs a directory}"; shift 2 ;;
    --candidate) candidate="${2:?--candidate needs a commit}"; shift 2 ;;
    --component-repo) component="${2:?--component-repo needs a directory}"; shift 2 ;;
    *) echo "usage: select-pages.sh [--repo DIR] [--candidate COMMIT] [--component-repo DIR]" >&2; exit 2 ;;
  esac
done

# Pages the site does not serve from a Markdown file of the same name (hugo.toml mount exclusions).
not_pages='^(README|CLAUDE|AGENTS)\.md$|^introduction/(roadmap|faq|related-projects|how-the-pieces-fit-together|quickstart)\.md$'

note() { printf 'note\t-\t%s\n' "$1"; }

# url_of REL PREFIX: the page's address for a Markdown path relative to its mount, or nothing for a
# file that is no page.
url_of() {
  local rel="$1" prefix="$2" base
  [[ "$rel" == *.md ]] || return 1
  base="${rel##*/}"
  [[ "$base" =~ ^(README|CLAUDE|AGENTS)\.md$ || "$rel" =~ $not_pages ]] && return 1
  rel="${rel%.md}"
  case "${rel##*/}" in _index | index) rel="${rel%"${rel##*/}"}" ;; esac
  rel="${rel%/}"
  if [[ -z "$rel" ]]; then echo "$prefix"; else echo "${prefix}${rel}/"; fi
}

# emit KIND STRIP PREFIX PATH: one line for a changed path, when it is a page.
emit() {
  local kind="$1" strip="$2" prefix="$3" path="$4" url
  url="$(url_of "${path#"$strip"}" "$prefix")" || return 0
  printf '%s\t%s\t%s\n' "$kind" "$url" "$path"
}

# classify STATUS A B STRIP PREFIX: maps one line of git diff --name-status.
classify() {
  local status="$1" a="$2" b="$3" strip="$4" prefix="$5"
  case "$status" in
    D) emit deleted "$strip" "$prefix" "$a" ;;
    R100) emit unchanged "$strip" "$prefix" "$b" ;;
    R*) emit review "$strip" "$prefix" "$b" ;;
    *) emit review "$strip" "$prefix" "$a" ;;
  esac
}

# changes DIR FROM TO PATH STRIP PREFIX: the pages changed between two commits of DIR; an empty FROM
# means every page that exists at TO.
changes() {
  local dir="$1" from="$2" to="$3" path="$4" strip="$5" prefix="$6" status a b p
  if [[ -z "$from" ]]; then
    while IFS= read -r p; do emit review "$strip" "$prefix" "$p"; done < <(git -C "$dir" ls-tree -r --name-only "$to" -- "$path")
    return 0
  fi
  while IFS=$'\t' read -r status a b; do
    classify "$status" "$a" "$b" "$strip" "$prefix"
  done < <(git -C "$dir" -c core.quotepath=off diff --name-status -M "$from" "$to" -- "$path")
}

# last_final DIR: the newest final docs release tag that is an ancestor of HEAD, or nothing.
last_final() {
  git -C "$1" tag --list 'docs-v*' --merged HEAD | grep -E '^docs-v[0-9]+\.[0-9]+\.[0-9]+$' | sort -V | tail -n 1 || true
}

# kubemoot_of DIR TAG: the kubemoot commit a docs tag records in its message.
kubemoot_of() {
  git -C "$1" for-each-ref --format='%(contents)' "refs/tags/$2" | sed -n 's/^Built with kubemoot docs @ \([0-9a-f]\{40\}\).*/\1/p' | head -n 1
}

# candidate_tag DIR COMMIT: the newest candidate tag on the commit.
candidate_tag() {
  git -C "$1" tag --points-at "$2" --list 'docs-v*-rc.*' | sort -V | tail -n 1
}

select_site() {
  local tag="$1"
  if [[ -z "$tag" ]]; then
    note "no final docs release tag yet: every page is read"
    changes "$repo" "" HEAD content/en content/en/ /
  else
    note "pages changed since ${tag}"
    changes "$repo" "$tag" HEAD content/en content/en/ /
  fi
}

# select_component TAG: the component docs between the kubemoot commits of the last final tag and the candidate.
select_component() {
  local tag="$1" from="" to="" ctag=""
  [[ -n "$component" ]] || return 0
  if [[ -n "$candidate" ]]; then
    ctag="$(candidate_tag "$repo" "$candidate")"
    [[ -z "$ctag" ]] || to="$(kubemoot_of "$repo" "$ctag")"
  fi
  if [[ -z "$to" ]] || ! git -C "$component" cat-file -e "${to}^{commit}" 2>/dev/null; then
    note "component docs not read: the candidate records no kubemoot commit this clone holds"
    return 0
  fi
  [[ -z "$tag" ]] || from="$(kubemoot_of "$repo" "$tag")"
  if [[ -n "$from" ]] && ! git -C "$component" cat-file -e "${from}^{commit}" 2>/dev/null; then
    note "component docs: the last final tag's kubemoot commit is not in this clone, so every component page is read"
    from=""
  fi
  changes "$component" "$from" "$to" docs docs/ /docs/
}

tag="$(last_final "$repo")"
select_site "$tag"
select_component "$tag"
