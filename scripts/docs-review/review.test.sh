#!/usr/bin/env bash
# Tests page-text.sh, door-client.sh and review.sh against a fake Moot door (test-fake-door.py): a page's
# prose is read without its code, one question goes per page in sequence, a long page goes in sections of
# whole paragraphs, a crew that is not Ready, not listed, unreachable or refusing the token ends the run
# with "not run" and exit 0, a crew that answers garbage or nothing is a result for that page and the
# other pages are still reviewed, a page the preview lacks or that holds only code is skipped with the
# reason, no selected page asks nothing, and no output line is a workflow command.
#   scripts/docs-review/review.test.sh
set -euo pipefail

here="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=scripts/test-lib.sh
. "$here/../test-lib.sh"
work="$(mktemp -d)"
trap 'stop_stubs; rm -rf "$work"' EXIT

# The fake door runs in its own directory, whose files steer it and which holds its request log.
door_dir="$work/door"
mkdir -p "$door_dir"
printf 'test-token' >"$door_dir/token"
url=""
serve_dir "$door_dir" url "$here/test-fake-door.py"
printf 'test-token' >"$work/token"
export DOCS_REVIEW_URL="$url" DOCS_REVIEW_TOKEN_FILE="$work/token"

set_door() { printf '%s' "$2" >"$door_dir/$1"; }
reset_door() { printf "test-token" >"$door_dir/token"; rm -f "$door_dir"/ready "$door_dir"/mode "$door_dir"/garbage-for "$door_dir"/requests.log; : >"$door_dir/requests.log"; }

# The preview: a prose page, a page of only code, a long page of three paragraphs and a page with markup.
preview="$work/preview"
mkdir -p "$preview/a" "$preview/code" "$preview/long" "$preview/markup"
printf '<html><body><nav>Menu</nav><main><h1>Alpha</h1><p>First paragraph.</p></main><footer>Foot</footer></body></html>' >"$preview/a/index.html"
printf '<html><body><main><pre>only_code()</pre></main></body></html>' >"$preview/code/index.html"
printf '<html><body><main><p>%s</p><p>%s</p><p>%s</p></main></body></html>' "$(printf 'a%.0s' {1..60})" "$(printf 'b%.0s' {1..60})" "$(printf 'c%.0s' {1..60})" >"$preview/long/index.html"
printf '<main><p>Tom &amp; Jerry &lt;run&gt;</p><script>var x = 1;</script><pre>hidden</pre><p>Second <code>inline</code> text</p></main>' >"$preview/markup/index.html"

expect_status "page text keeps the prose and drops the menu, footer, code and scripts" 0 test "$("$here/page-text.sh" "$preview/markup/index.html")" = "$(printf 'Tom & Jerry <run>\n\nSecond inline text')"
printf '<main><p>Kept paragraph.</p><pre>never closed code' >"$preview/markup/unclosed-pre.html"
expect_status "an unclosed code block is dropped to the end and the prose before it is kept" 0 test "$("$here/page-text.sh" "$preview/markup/unclosed-pre.html")" = "Kept paragraph."
printf '<main><p>Kept paragraph.</p><p>Text with <b unclosed tag and more' >"$preview/markup/unclosed-tag.html"
expect_status "an unclosed tag ends the text without losing what came before" 0 test "$("$here/page-text.sh" "$preview/markup/unclosed-tag.html")" = "$(printf 'Kept paragraph.\n\nText with')"
printf '<html><main><p>No closing main.</p>' >"$preview/markup/unclosed-main.html"
expect_status "an unclosed main element reads to the end" 0 test "$("$here/page-text.sh" "$preview/markup/unclosed-main.html")" = "No closing main."
expect_status "a page of only code has no text" 0 test -z "$("$here/page-text.sh" "$preview/code/index.html")"
mkdir -p "$preview/table" "$preview/entities"
printf '<main><table>\n<tr>\n<th>Field</th>\n<th>Type</th>\n</tr>\n<tr><td>relayContext</td><td>bool</td><td></td><td>Keep</td></tr>\n</table></main>' >"$preview/table/index.html"
expect_status "the cells of a table row are separated and rows stay apart" 0 test "$("$here/page-text.sh" "$preview/table/index.html")" = "$(printf 'Field | Type\n\nrelayContext | bool | | Keep')"
printf '<main><p>It&rsquo;s &lsquo;a&rsquo; &ldquo;b&rdquo;&hellip; 1&ndash;2&mdash;3 &#43;&#x2B; &#8217; &amp;rsquo; &unknown; &#0;</p></main>' >"$preview/entities/index.html"
expect_status "named and numeric entities are decoded once, and unknown ones are kept" 0 test "$("$here/page-text.sh" "$preview/entities/index.html")" = "$(printf 'It\xe2\x80\x99s \xe2\x80\x98a\xe2\x80\x99 \xe2\x80\x9cb\xe2\x80\x9d\xe2\x80\xa6 1\xe2\x80\x932\xe2\x80\x943 ++ \xe2\x80\x99 &rsquo; &unknown; &#0;')"
expect_status "page text without a file is a usage error" 2 "$here/page-text.sh" "$work/none.html"

# row KIND PATH SOURCE: one line of a selection.
row() { printf '%s\t%s\t%s\n' "$1" "$2" "$3"; }
pages="$work/pages.tsv"
outdir="$work/out"
run_review() { rm -rf "$outdir"; DOCS_REVIEW_MAX_CHARS="${MAX:-12000}" "$here/review.sh" --pages "$pages" --preview "$preview" --out "$outdir" --summary "$work/job-summary.md"; }
status_of() { jq -r --arg p "$1" '.[] | select(.page == $p) | .status' "$outdir/findings.json"; }
posts() { grep -c '^POST' "$door_dir/requests.log" || true; }

# Ready crew, three pages: one prose, one code only, one that the preview lacks.
reset_door
{
  row note - "since docs-v1.0.0"
  row review /a/ content/en/a.md
  row review /code/ content/en/code.md
  row review /zz/ content/en/zz.md
  row deleted /gone/ content/en/gone.md
  row unchanged /moved/ content/en/moved.md
} >"$pages"
expect_status "a run with a Ready crew exits 0" 0 run_review
expect_status "the prose page is reviewed" 0 test "$(status_of /a/)" = reviewed
expect_status "a page of only code is skipped" 0 test "$(status_of /code/)" = skipped
expect_status "a page the preview lacks is skipped" 0 test "$(status_of /zz/)" = skipped
expect_status "the skip reason is in the summary" 0 grep -q 'no prose to read' "$outdir/summary.md"
expect_status "exactly one question was asked, for the one readable page" 0 test "$(posts)" = 1
expect_status "every request carried the token" 0 test -z "$(grep -c 'auth=bad' "$door_dir/requests.log" | grep -v '^0$' || true)"
expect_status "the summary names the removed and renamed pages and the base tag" 0 grep -q 'removed since the last release, not read: /gone/' "$outdir/summary.md"
expect_status "the job summary file received the summary" 0 grep -q 'Docs review (advisory)' "$work/job-summary.md"
expect_status "the answer is in the page file" 0 grep -q 'Found one passage' "$outdir/pages/a.md"
expect_status "no summary line is a workflow command" 1 grep -q '^::' "$outdir/summary.md"

# Sequence: the crew list is read once, then each page is a question followed by its stream before the next question.
{ row review /a/ x; row review /long/ x; } >"$pages"
reset_door
MAX=100 run_review >/dev/null
expect_status "a long page goes in sections of whole paragraphs, in sequence" 0 test "$(awk '{print $1}' "$door_dir/requests.log" | tr '\n' ' ')" = "GET POST GET POST GET POST GET POST GET "
expect_status "the long page took three questions" 0 grep -c 'page=Page: /long/ (section [123] of 3)' "$door_dir/requests.log"
expect_status "the crew list was read once" 0 test "$(grep -c 'GET /api/v1/crews' "$door_dir/requests.log")" = 1

# A crew that answers garbage, nothing or an error is a result for the page; the next page is still reviewed.
for mode in garbage empty error; do
  reset_door
  set_door mode "$mode"
  run_review >/dev/null
  expect_status "a crew that answers ${mode}: the page says no usable answer" 0 test "$(status_of /a/)" = "no usable answer"
  expect_status "a crew that answers ${mode}: the next page is still asked" 0 test "$(status_of /long/)" = "no usable answer"
  expect_status "a crew that answers ${mode}: the run exits 0 and every page is in the findings" 0 test "$(jq length "$outdir/findings.json")" = 2
done
reset_door
set_door garbage-for "Page: /a/"
run_review >/dev/null
expect_status "one page with garbage does not stop the other" 0 test "$(status_of /a/)|$(status_of /long/)" = "no usable answer|reviewed"

# The crew is not ready, not listed or the door fails: not run, nothing asked, exit 0.
for state in false absent 500; do
  reset_door
  set_door ready "$state"
  expect_status "crew state ${state}: exit 0" 0 run_review
  expect_status "crew state ${state}: the summary says not run" 0 grep -q 'Not run: the crew was not ready' "$outdir/summary.md"
  expect_status "crew state ${state}: no question was asked" 0 test "$(posts)" = 0
  expect_status "crew state ${state}: the crew list was read once, not polled" 0 test "$(wc -l <"$door_dir/requests.log")" = 1
done
reset_door
set_door token "another-token"
expect_status "a door that refuses the token is not run, exit 0" 0 run_review
expect_status "a refused token says so" 0 grep -q 'HTTP 401' "$outdir/summary.md"
expect_status "an unreachable door is not run, exit 0" 0 env DOCS_REVIEW_URL="http://127.0.0.1:9" "$here/review.sh" --pages "$pages" --preview "$preview" --out "$work/out2"
expect_status "an unreachable door says it could not be reached" 0 grep -q 'could not be reached' "$work/out2/summary.md"

# A missing token file or door address is its own "Not run" line, apart from a crew that is not ready.
reset_door
{ row review /a/ x; } >"$pages"
expect_status "a missing token file is not run, exit 0" 0 env DOCS_REVIEW_TOKEN_FILE="$work/no-token" "$here/review.sh" --pages "$pages" --preview "$preview" --out "$work/o4"
expect_status "a missing token file is its own line" 0 grep -q '^Not run: no ServiceAccount token at '"$work"'/no-token\.$' "$work/o4/summary.md"
expect_status "a missing token file is not said as a crew that is not ready" 1 grep -q 'not ready' "$work/o4/summary.md"
expect_status "no door address is not run, exit 0" 0 env -u DOCS_REVIEW_URL "$here/review.sh" --pages "$pages" --preview "$preview" --out "$work/o5"
expect_status "no door address is its own line" 0 grep -q '^Not run: DOCS_REVIEW_URL' "$work/o5/summary.md"

# No review line: nothing is asked.
reset_door
{ row note - "since docs-v1.0.0"; row deleted /gone/ x; } >"$pages"
expect_status "no page to review exits 0" 0 run_review
expect_status "no page to review says so and asks nothing" 0 grep -q 'nothing to review' "$outdir/summary.md"
expect_status "no page to review does not read the crew list" 0 test "$(wc -l <"$door_dir/requests.log")" = 0
expect_status "an empty selection file gives an empty findings list" 0 test "$(: >"$pages"; run_review >/dev/null; jq length "$outdir/findings.json")" = 0

# The must-cover question: one more question after the page reviews, with the list and the pages' text.
cover_file="$work/must-cover.md"
printf '# Docs to cover\n\nFormat line.\n\n- **First.** The docs say the first thing.\n- **Second.** The docs say the second thing.\n' >"$cover_file"
{ row review /a/ x; row review /long/ x; } >"$pages"
run_cover() { rm -rf "$outdir"; DOCS_REVIEW_COVER_CHARS="${COVER:-60000}" "$here/review.sh" --pages "$pages" --preview "$preview" --out "$outdir" --must-cover "${1:-$cover_file}"; }
reset_door
expect_status "a run with a must-cover list exits 0" 0 run_cover
expect_status "the list is asked once, after the pages" 0 test "$(awk '{print $1 " " $3}' "$door_dir/requests.log" | grep -c 'POST')" = 3
expect_status "the last question is the list" 0 test "$(grep '^POST' "$door_dir/requests.log" | tail -n 1 | sed 's/.*page=//')" = "List: must-cover"
expect_status "the list entry is reviewed" 0 test "$(status_of must-cover)" = reviewed
expect_status "the list entry holds the crew's answer" 0 grep -q 'Found one passage' "$outdir/pages/must-cover.md"
reset_door
set_door garbage-for "List: must-cover"
run_cover >/dev/null
expect_status "a crew that answers garbage to the list is no usable answer, the pages stay reviewed" 0 test "$(status_of must-cover)|$(status_of /a/)" = "no usable answer|reviewed"
reset_door
printf '# Docs to cover\n\nNo item yet.\n' >"$work/empty-cover.md"
run_cover "$work/empty-cover.md" >/dev/null
expect_status "a list with no item is skipped and asks nothing about it" 0 test "$(status_of must-cover)|$(posts)" = "skipped|2"
reset_door
run_cover "$work/none.md" >/dev/null
expect_status "a missing list file asks nothing and records nothing" 0 test "$(jq '[.[] | select(.page == "must-cover")] | length' "$outdir/findings.json")|$(posts)" = "0|2"
reset_door
set_door ready false
run_cover >/dev/null
expect_status "a crew that is not Ready is not asked the list either" 0 test "$(posts)" = 0

# Usage and configuration.
expect_status "a missing selection file is a usage error" 2 "$here/review.sh" --pages "$work/none" --preview "$preview" --out "$work/o3"
expect_status "no door address is a configuration error" 2 env -u DOCS_REVIEW_URL "$here/door-client.sh" ready
expect_status "no token file is a configuration error" 2 env DOCS_REVIEW_TOKEN_FILE="$work/missing" "$here/door-client.sh" ready
expect_status "an unknown door-client mode is a usage error" 2 "$here/door-client.sh" nonsense

finish
