#!/usr/bin/env bash
# Extracts the kmctl and kubectl commands from the fenced code blocks of documentation pages, in
# page order, so the install test can run what the docs tell a reader to type.
#   scripts/extract-commands.sh [-m MAP_FILE] PAGE.md...
#
# Which blocks count: fences with the language sh, bash or console. In sh and bash blocks a line that
# starts with kmctl or kubectl is a command; in console blocks only a line that starts with "$ " is
# (the prompt is dropped). A backslash at the end of a line joins it to the next one. Everything else
# (comments, output, curl lines, other languages) is ignored.
#
# A block that must not run, for one with a placeholder the reader fills in or a command that never
# returns, is opted out with an HTML comment on the line right before its opening fence:
#   <!-- not-run: REASON -->
# A missing reason is an error, and so is an opt-out on a block without a kmctl or kubectl command, so
# an opt-out cannot outlive its command.
#
# Placeholders the test can fill: MAP_FILE holds one NAME<TAB>VALUE per line (# starts a comment); each
# whole word NAME in a command to run is replaced by VALUE. The commands in the pages stay as written.
#
# Output, one tab separated record per command:
#   run   PAGE:LINE   COMMAND
#   skip  PAGE:LINE   REASON   COMMAND
# LINE is the line of the command's first line. Exit: 0 done, 1 a page broke the rules above
# (named by page and line), 2 usage or an unreadable file.
set -euo pipefail

usage() {
  echo "usage: extract-commands.sh [-m MAP_FILE] PAGE.md..." >&2
  exit 2
}

map_file=""
if [[ "${1:-}" = -m ]]; then
  [[ $# -ge 2 ]] || usage
  map_file="$2"
  shift 2
fi
[[ $# -ge 1 ]] || usage
for file in "$@" ${map_file:+"$map_file"}; do
  [[ -r "$file" ]] || { echo "extract-commands: cannot read ${file}" >&2; exit 2; }
done

# The awk program: a line reader that tracks fences, an opt-out comment and the lines of the open block.
read -r -d '' program <<'AWK' || true
function fail(message) {
  printf "extract-commands: %s:%d: %s\n", FILENAME, FNR, message > "/dev/stderr"
  bad = 1
  exit 1
}

function trim(text) {
  sub(/^[ \t]+/, "", text)
  sub(/[ \t\r]+$/, "", text)
  return text
}

function is_word_char(c) { return c ~ /^[A-Za-z0-9_]$/ }

# replace_word TEXT NAME VALUE: TEXT with every whole word NAME replaced by VALUE.
function replace_word(text, name, value,    out, pos, end, prefix, before, after) {
  out = ""
  while ((pos = index(text, name)) > 0) {
    end = pos + length(name)
    prefix = out substr(text, 1, pos - 1)
    before = substr(prefix, length(prefix), 1)
    after = substr(text, end, 1)
    if (is_word_char(before) || is_word_char(after)) {
      out = out substr(text, 1, end - 1)
    } else {
      out = out substr(text, 1, pos - 1) value
    }
    text = substr(text, end)
  }
  return out text
}

function fill(command,    i) {
  for (i = 1; i <= names; i++) {
    command = replace_word(command, name[i], value[i])
  }
  return command
}

function load_map(    line, fields) {
  while ((getline line < map_file) > 0) {
    if (line ~ /^[ \t]*(#|$)/) continue
    if (split(line, fields, "\t") != 2 || fields[1] == "") {
      printf "extract-commands: %s: a map line is NAME<TAB>VALUE: %s\n", map_file, line > "/dev/stderr"
      bad = 1
      exit 1
    }
    names++
    name[names] = fields[1]
    value[names] = fields[2]
  }
}

# command_of TEXT LANG: the command a joined line holds, or empty.
function command_of(text, lang) {
  text = trim(text)
  if (lang == "console") {
    if (substr(text, 1, 2) != "$ ") return ""
    text = trim(substr(text, 3))
  }
  return (text ~ /^(kmctl|kubectl)([ \t]|$)/) ? text : ""
}

# Joins lines that end in a backslash with the line after them; each record is "LINE<TAB>TEXT".
function joined(    i, text, start, result, count) {
  count = 0
  for (i = 1; i <= block_lines; i++) {
    text = trim(block[i])
    start = block_start[i]
    while (text ~ /\\$/ && i < block_lines) {
      sub(/\\$/, "", text)
      i++
      text = trim(text) " " trim(block[i])
    }
    count++
    result[count] = start "\t" text
  }
  join_count = count
  for (i = 1; i <= count; i++) joined_line[i] = result[i]
}

function emit(lang,    i, parts, command, found) {
  joined()
  found = 0
  for (i = 1; i <= join_count; i++) {
    split(joined_line[i], parts, "\t")
    command = command_of(substr(joined_line[i], length(parts[1]) + 2), lang)
    if (command == "") continue
    found++
    if (reason == "") {
      printf "run\t%s:%s\t%s\n", FILENAME, parts[1], fill(command)
    } else {
      printf "skip\t%s:%s\t%s\t%s\n", FILENAME, parts[1], reason, command
    }
  }
  if (reason != "" && found == 0) {
    fail("the not-run comment on the block from line " fence_line " has no kmctl or kubectl command to opt out")
  }
}

function end_block() {
  if (lang == "sh" || lang == "bash" || lang == "console") emit(lang)
  in_fence = 0
  reason = ""
}

# parse_not_run LINE: the reason of a not-run comment; fails when it has none.
function parse_not_run(line,    body) {
  body = line
  sub(/^[ \t]*<!--[ \t]*not-run[ \t]*:?/, "", body)
  sub(/[ \t]*-->[ \t]*$/, "", body)
  body = trim(body)
  if (line !~ /^[ \t]*<!--[ \t]*not-run[ \t]*:/ || body == "") {
    fail("a not-run comment needs a reason: <!-- not-run: REASON -->")
  }
  return body
}

function open_fence(line,    text, language) {
  text = trim(line)
  fence_char = substr(text, 1, 1)
  fence_size = 0
  while (substr(text, fence_size + 1, 1) == fence_char) fence_size++
  language = trim(substr(text, fence_size + 1))
  sub(/[ \t{].*$/, "", language)
  lang = tolower(language)
  in_fence = 1
  block_lines = 0
  fence_line = FNR
}

function is_open_fence(line,    text) {
  text = trim(line)
  return text ~ /^```/ || text ~ /^~~~/
}

function is_close_fence(line,    text, i) {
  text = trim(line)
  if (length(text) < fence_size) return 0
  for (i = 1; i <= length(text); i++) {
    if (substr(text, i, 1) != fence_char) return 0
  }
  return 1
}

function finish_file() {
  if (in_fence) fail("the code fence from line " fence_line " is never closed")
  if (pending != "") fail("the not-run comment on line " pending_line " is not followed by a code fence")
}

BEGIN { if (map_file != "") load_map() }

in_fence {
  if (is_close_fence($0)) { end_block() }
  else { block_lines++; block[block_lines] = $0; block_start[block_lines] = FNR }
  next
}

pending != "" {
  if (!is_open_fence($0)) fail("the not-run comment on line " pending_line " is not followed by a code fence")
  reason = pending
  pending = ""
  open_fence($0)
  next
}

/^[ \t]*<!--[ \t]*not-run/ { pending = parse_not_run($0); pending_line = FNR; next }

is_open_fence($0) { reason = ""; open_fence($0); next }

END { if (!bad) finish_file() }
AWK

status=0
for page in "$@"; do
  awk -v map_file="$map_file" "$program" "$page" || status=$?
  ((status == 0)) || exit 1
done
