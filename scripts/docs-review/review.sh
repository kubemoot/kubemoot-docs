#!/usr/bin/env bash
# Runs the docs review: asks the docs review crew about each selected page, one question per page (a
# long page in sections of whole paragraphs), in sequence, and writes the findings. The review is
# advisory: whatever the crew says, or fails to say, is a result in the findings and the exit status
# is 0. A crew that is not Ready ends the run at once with "not run" and the reason (the Ready state is
# read once through the door; nothing polls and nothing waits on a timer).
#   scripts/docs-review/review.sh --pages FILE --preview DIR --out DIR [--summary FILE]
# FILE is the output of select-pages.sh; DIR (preview) holds the downloaded preview (DIR/<path>/index.html).
# Writes OUT/findings.json (one entry per page: page, source, status, reason, answer), OUT/pages/*.md
# (one Markdown file per page) and OUT/summary.md, and appends the summary to --summary when given
# (the job summary). Never writes a workflow command or an annotation: the crew's text goes to files.
# Env: DOCS_REVIEW_MAX_CHARS (a section's largest size, default 12000). The door's env is door-client.sh's.
# Exit: 0 whatever the crew says; 2 usage.
set -euo pipefail

here="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
pages="" preview="" out="" summary=""
while (($# > 0)); do
  case "$1" in
    --pages) pages="${2:?}"; shift 2 ;;
    --preview) preview="${2:?}"; shift 2 ;;
    --out) out="${2:?}"; shift 2 ;;
    --summary) summary="${2:?}"; shift 2 ;;
    *) pages=""; break ;;
  esac
done
[[ -f "$pages" && -n "$preview" && -n "$out" ]] || { echo "usage: review.sh --pages FILE --preview DIR --out DIR [--summary FILE]" >&2; exit 2; }
max="${DOCS_REVIEW_MAX_CHARS:-12000}"
mkdir -p "$out/pages" "$out/entries"
md="$out/summary.md"
client="$here/door-client.sh"

say() { printf '%s\n' "$*" >>"$md"; }

# finish: publishes the summary and findings, then exits 0.
finish() {
  jq -s '.' "$out"/entries/*.json >"$out/findings.json" 2>/dev/null || echo '[]' >"$out/findings.json"
  [[ -z "$summary" ]] || cat "$md" >>"$summary"
  echo "docs-review: $(jq 'length' "$out/findings.json") page(s) in the findings, summary in ${md}"
  exit 0
}

# slug URLPATH: a file name for a page.
slug() {
  local s="${1#/}"
  s="${s%/}"
  [[ -n "$s" ]] || s=index
  printf '%s' "${s//\//_}"
}

# entry URLPATH SOURCE STATUS REASON ANSWER: records one page's result as JSON.
entry() {
  jq -n --arg page "$1" --arg source "$2" --arg status "$3" --arg reason "$4" --arg answer "$5" \
    '{page: $page, source: $source, status: $status, reason: $reason, answer: $answer}' >"$out/entries/$(slug "$1").json"
}

# sections TEXTFILE DIR: splits a page's text on blank lines into files of whole paragraphs, none larger
# than the limit unless one paragraph is.
sections() {
  awk -v max="$max" -v dir="$2" 'BEGIN { RS = ""; ORS = ""; n = 0; cur = "" }
    function flush() { if (cur != "") { n++; printf "%s\n", cur > sprintf("%s/%04d", dir, n); close(sprintf("%s/%04d", dir, n)); cur = "" } }
    { if (cur != "" && length(cur) + length($0) + 2 > max) flush(); cur = (cur == "" ? $0 : cur "\n\n" $0) }
    END { flush() }' "$1"
}

# question URLPATH INDEX COUNT SECTIONFILE: the question for one section.
question() {
  printf 'Review this documentation page for passages that read as machine-generated.\nPage: %s (section %s of %s)\n\n' "$1" "$2" "$3"
  cat "$4"
}

# review_page URLPATH SOURCE: asks about one page and records the result.
review_page() {
  local url="$1" source="$2" html text dir n i f answers="" reply
  html="${preview%/}${url}index.html"
  [[ -f "$html" ]] || { entry "$url" "$source" skipped "the preview has no such page" ""; return 0; }
  text="$(mktemp)"
  "$here/page-text.sh" "$html" >"$text" 2>/dev/null || true
  if [[ ! -s "$text" ]]; then
    rm -f "$text"
    entry "$url" "$source" skipped "no prose to read (a page of code or front matter only)" ""
    return 0
  fi
  dir="$(mktemp -d)"
  sections "$text" "$dir"
  n="$(find "$dir" -type f | wc -l)"
  i=0
  for f in "$dir"/*; do
    i=$((i + 1))
    if ! reply="$(question "$url" "$i" "$n" "$f" | "$client" ask 2>"$dir/reason")"; then
      entry "$url" "$source" "no usable answer" "section ${i} of ${n}: $(head -c 300 "$dir/reason")" "$answers"
      rm -rf "$dir" "$text"
      return 0
    fi
    answers="${answers:+${answers}$'\n\n'}${reply}"
  done
  rm -rf "$dir" "$text"
  entry "$url" "$source" reviewed "" "$answers"
}

# render: the summary and one Markdown file per page, from the entries.
render() {
  local file url status
  for file in "$out"/entries/*.json; do
    [[ -e "$file" ]] || continue
    url="$(jq -r '.page' "$file")"
    status="$(jq -r '.status' "$file")"
    say "### ${url}"
    say ""
    say "Status: ${status}$(jq -r 'if .reason != "" then " (" + .reason + ")" else "" end' "$file")"
    say ""
    if [[ "$status" == reviewed || "$status" == "no usable answer" ]]; then jq -r '.answer' "$file" >>"$md"; say ""; fi
    { printf '# %s\n\nSource: %s\n\nStatus: %s\n\n' "$url" "$(jq -r '.source' "$file")" "$status"; jq -r '.answer' "$file"; } >"$out/pages/$(basename "${file%.json}").md"
  done
}

# lists: the selection's notes, removed pages and renamed-only pages, as summary lines.
lists() {
  local kind url text
  while IFS=$'\t' read -r kind url text; do
    case "$kind" in
      note) say "- ${text}" ;;
      deleted) say "- removed since the last release, not read: ${url}" ;;
      unchanged) say "- renamed without changes, not read: ${url}" ;;
    esac
  done <"$pages"
}

: >"$md"
say "## Docs review (advisory)"
say ""
say "The reviewer is a Kubemoot crew that reads for texture, never for truth. Findings are suggestions for the writer and fail nothing."
say ""
lists
mapfile -t todo < <(awk -F'\t' '$1 == "review" {print $2 "\t" $3}' "$pages")
if ((${#todo[@]} == 0)); then
  say ""
  say "No page changed since the last release, so there is nothing to review."
  finish
fi
if ! reason="$("$client" ready)"; then
  say ""
  say "Not run: the crew was not ready, so no page was sent. ${reason}. Run the job again once the crew is Ready."
  finish
fi
for line in "${todo[@]}"; do
  IFS=$'\t' read -r url source <<<"$line"
  review_page "$url" "$source"
done
say ""
render
finish
