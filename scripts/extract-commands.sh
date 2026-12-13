#!/usr/bin/env bash
# Extracts the kmctl and kubectl commands from the fenced code blocks of documentation pages, in
# page order, so the install test can run what the docs tell a reader to type.
#   scripts/extract-commands.sh [-m MAP_FILE] PAGE.md...
#
# Which blocks count: fences with the language sh, bash or console. In sh and bash blocks a line that
# starts with kmctl or kubectl is a command; in console blocks only a line that starts with "$ " is
# (the prompt is dropped). A backslash at the end of a line joins it to the next one. Other lines
# (comments, output, curl lines) are ignored. Nothing is skipped silently: a kmctl or kubectl command
# in a fence with no language or a language that is not a command language (text, yaml, json and the
# like are) is an error, so is a "$ " prompt in a sh or bash block, and so is a line that holds kmctl or
# kubectl as a word without starting with it (FOO=1 kubectl, sudo kmctl).
#
# A block that must not run, for one with a placeholder the reader fills in or a command that never
# returns, is opted out with an HTML comment on the line right before its opening fence:
#   <!-- not-run: REASON -->
# A missing reason (or one with a tab in it) is an error, and so is an opt-out on a block without a
# kmctl or kubectl command, so an opt-out cannot outlive its command. It works for a block in any language.
#
# Placeholders the test can fill: MAP_FILE holds one NAME<TAB>VALUE per line (# starts a comment); each
# whole word NAME in a command to run is replaced by VALUE. The commands in the pages stay as written.
# A command to run that still holds a <...> or an ALLCAPS placeholder after that is an error.
#
# The commands run through a shell, so a command to run may not hold ; & | ` $ ( ) < > (quotes are
# fine): a page cannot make the test run something else.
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
function fail_at(line, message) {
  printf "extract-commands: %s:%d: %s\n", FILENAME, line, message > "/dev/stderr"
  bad = 1
  exit 1
}

function fail(message) { fail_at(FNR, message) }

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

function is_tool_char(c) { return c ~ /^[A-Za-z0-9_.\/-]$/ }

# has_tool TEXT: true when kmctl or kubectl stands in TEXT as a word of its own (not part of a path or a name).
function has_tool(text,    names, i, name, pos, rest, before, after, offset) {
  split("kmctl kubectl", names, " ")
  for (i = 1; i <= 2; i++) {
    name = names[i]
    rest = text
    offset = 0
    while ((pos = index(rest, name)) > 0) {
      before = (offset + pos > 1) ? substr(text, offset + pos - 1, 1) : ""
      after = substr(rest, pos + length(name), 1)
      if (!is_tool_char(before) && !is_tool_char(after)) return 1
      offset += pos + length(name) - 1
      rest = substr(text, offset + 1)
    }
  }
  return 0
}

function starts_with_tool(text) { return text ~ /^(kmctl|kubectl)([ \t]|$)/ }

# Languages whose blocks hold no commands to run: output, data and the like.
function is_data_language(lang) {
  return lang ~ /^(text|txt|plaintext|output|yaml|yml|json|jsonc|toml|ini|diff|log)$/
}

# strict_command TEXT LANG LINE: the command a line of a block that must run holds (empty when none); fails on a line
# that would be skipped silently.
function strict_command(text, lang, line,    body) {
  text = trim(text)
  if (lang == "sh" || lang == "bash") {
    if (substr(text, 1, 2) == "$ ") fail_at(line, "a prompt line in a " lang " block: write the command without \"$ \", or use a console block")
    body = text
  } else if (lang == "console") {
    if (substr(text, 1, 2) != "$ ") return ""
    body = trim(substr(text, 3))
  } else {
    body = (substr(text, 1, 2) == "$ ") ? trim(substr(text, 3)) : text
    if (starts_with_tool(body) && !is_data_language(lang)) {
      fail_at(line, "a kmctl or kubectl command in a fence with " (lang == "" ? "no language" : "the language " lang) ": use sh, bash or console, or mark the block not-run")
    }
    return ""
  }
  if (starts_with_tool(body)) return body
  if (has_tool(body)) fail_at(line, "the line holds kmctl or kubectl without starting with it, so the test would skip it: " body)
  return ""
}

# optout_command TEXT: a command of a block marked not-run: any language, an optional prompt.
function optout_command(text) {
  text = trim(text)
  if (substr(text, 1, 2) == "$ ") text = trim(substr(text, 3))
  return starts_with_tool(text) ? text : ""
}

# check_command COMMAND LINE: fails on a command the test must not run.
function check_command(command, line) {
  if (command ~ /<[^<>]*>/ || command ~ /(^|[^A-Za-z0-9_])[A-Z][A-Z0-9_]+([^A-Za-z0-9_]|$)/) {
    fail_at(line, "a placeholder in a command to run (a <...> or ALLCAPS word): fill it from the map file, or mark the block not-run: " command)
  }
  if (command ~ /[;&|`$()<>]/) {
    fail_at(line, "a shell metacharacter (; & | ` $ ( ) < >) in a command to run: " command)
  }
}

# Joins lines that end in a backslash with the line after them; each record is "LINE<TAB>TEXT".
function joined(    i, text, start, count) {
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
    joined_line[count] = start "\t" text
    joined_start[count] = start
    joined_text[count] = text
  }
  join_count = count
}

function emit(lang,    i, command, found) {
  joined()
  found = 0
  for (i = 1; i <= join_count; i++) {
    command = (reason == "") ? strict_command(joined_text[i], lang, joined_start[i]) : optout_command(joined_text[i])
    if (command == "") continue
    found++
    if (reason == "") {
      command = fill(command)
      check_command(command, joined_start[i])
      printf "run\t%s:%s\t%s\n", FILENAME, joined_start[i], command
    } else {
      printf "skip\t%s:%s\t%s\t%s\n", FILENAME, joined_start[i], reason, command
    }
  }
  if (reason != "" && found == 0) {
    fail("the not-run comment on the block from line " fence_line " has no kmctl or kubectl command to opt out")
  }
}

function end_block() {
  emit(lang)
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
  if (body ~ /\t/) fail("a not-run reason may not hold a tab")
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
