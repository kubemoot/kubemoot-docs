#!/usr/bin/env bash
# Downloads the two OpenSSF badges of the landing and community pages once per build, so the site
# serves them itself and a visitor's browser loads no image from another host. The files are the
# services' own badge images (not redrawn, so they never look like an imitation and follow the
# services' look). Output, in OUT_DIR (default assets/badges, gitignored):
#   scorecard.svg       from api.scorecard.dev, following its redirect
#   best-practices.svg  from bestpractices.dev
#   NAME.txt            the alt text: the live value read from the service's JSON API ("OpenSSF
#                       Scorecard: 7.5"), or "OpenSSF Scorecard badge" when that fails
#   state.json          fresh, reused or absent for each badge, read by layouts/shortcodes/badge.html
# A download is untrusted and is kept only when all of these hold:
#   - the content type is image/svg+xml and the body is at most 32 KiB (the read stops there, so a
#     chunked response cannot run past it)
#   - it has no DOCTYPE or ENTITY declaration, and parses as XML with an svg root
#   - every element is an SVG-namespace element on an allowlist (no script, foreignObject or frame)
#   - no attribute is an on* handler, an href that leaves the file, or a style holding url(), and
#     a style element holds no url(), @import, expression() or escape (checked on the parsed text,
#     so character references are already decoded); plain grep checks run as a second layer
# The image changes with the score, so nothing is pinned by hash.
# Fallback: when the fresh image fails, the copy the published site serves (PUBLISHED_URL/badges/NAME.svg)
# is checked the same way and reused, with a ::warning:: and alt text saying the value may not be
# current. When that fails too, no file is written, a ::warning:: is printed, and the shortcode
# shows a plain text link. The build never fails for a service problem.
#   scripts/fetch-badges.sh [OUT_DIR]
# Env: SCORECARD_BADGE_URL, BESTPRACTICES_BADGE_URL, SCORECARD_URL and BESTPRACTICES_URL set the
# endpoints, PUBLISHED_URL the live site, BADGE_PROTO the allowed schemes (default =https) and
# BADGE_STATE_FILE the state file; the tests serve localhost stubs.
# Exit: 0 always for a service problem, 2 for a missing tool.
set -euo pipefail

here="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
out="${1:-$here/../assets/badges}"
proto="${BADGE_PROTO:-=https}"
max_bytes=32768
scorecard_badge="${SCORECARD_BADGE_URL:-https://api.scorecard.dev/projects/github.com/kubemoot/kubemoot/badge}"
bestpractices_badge="${BESTPRACTICES_BADGE_URL:-https://www.bestpractices.dev/projects/15226/badge}"
published="${PUBLISHED_URL:-https://kubemoot.org}"
scorecard_api="${SCORECARD_URL:-https://api.scorecard.dev/projects/github.com/kubemoot/kubemoot}"
bestpractices_api="${BESTPRACTICES_URL:-https://www.bestpractices.dev/projects/15226.json}"

for tool in curl jq awk python3; do
  command -v "$tool" >/dev/null || { echo "fetch-badges: $tool is required" >&2; exit 2; }
done
mkdir -p "$out"
state_file="${BADGE_STATE_FILE:-$out/state.json}"
work="$(mktemp -d)"
trap 'rm -rf "$work"' EXIT

warn() { echo "::warning::fetch-badges: $1; the site shows a text link instead of the badge"; }

# api_body URL: the JSON answer, or nothing and a non-zero status.
api_body() {
  curl --fail --silent --location --max-time 20 --max-redirs 3 --proto "$proto" --proto-redir "$proto" "$1" 2>/dev/null
}

# score_of JSON: the score as "N.N" when it is a number from 0 to 10 with at most one decimal.
score_of() {
  local raw
  raw="$(jq -er 'if (.score | type) == "number" then (.score | tostring) else empty end' <<<"$1" 2>/dev/null)" || return 1
  [[ "$raw" =~ ^([0-9]|10)(\.[0-9])?$ ]] || return 1
  awk -v s="$raw" 'BEGIN { printf "%.1f", s }'
}

# level_of JSON: the display name of the badge level, from the known set only.
level_of() {
  local raw
  raw="$(jq -er '.badge_level | strings' <<<"$1" 2>/dev/null)" || return 1
  case "$raw" in
    in_progress) echo "in progress" ;;
    passing | silver | gold) echo "$raw" ;;
    *) return 1 ;;
  esac
}

# download URL FILE: the image into FILE (at most max_bytes plus one byte, so an oversize body is seen)
# when the content type is image/svg+xml, else a non-zero status.
download() {
  local hdr="$work/headers" rc="$work/curl-rc" type
  rm -f "$hdr" "$rc"
  { curl --fail --silent --location --max-time 20 --max-redirs 3 --proto "$proto" --proto-redir "$proto" \
      --dump-header "$hdr" --output - "$1" 2>/dev/null || echo "$?" >"$rc"; } | head -c $((max_bytes + 1)) >"$2"
  [[ ! -e "$rc" ]] || return 1
  # The last Content-Type of the header blocks (a redirect has one block per hop).
  type="$(tr -d '\r' <"$hdr" | awk 'tolower($1) == "content-type:" { sub(/^[^:]*:[ \t]*/, ""); t = tolower($0) } END { print t }')"
  [[ "$type" =~ ^image/svg\+xml(\;.*)?$ ]]
}

# svg_is_safe FILE: under the size limit, an svg document, and nothing that runs or loads.
svg_is_safe() {
  local f="$1"
  (($(wc -c <"$f") <= max_bytes)) || return 1
  ! grep -qiE '<!doctype|<!entity|<script|<foreignobject|<iframe|<embed|<object|javascript:|@import' "$f" || return 1
  ! grep -qiE "[[:space:]\"']on[a-z]+[[:space:]]*=" "$f" || return 1
  # Every href and url() points inside the file (#id).
  ! grep -oiE "href[[:space:]]*=[[:space:]]*[\"'][^\"']*" "$f" | grep -qviE "=[[:space:]]*[\"']#" || return 1
  ! grep -oiE 'url\([^)]*' "$f" | grep -qviE "url\([\"']?#" || return 1
  python3 -I - "$f" <<'PY'
import re
import sys
import xml.etree.ElementTree as ET

SVG = "http://www.w3.org/2000/svg"
ALLOWED = {"svg", "g", "path", "rect", "circle", "ellipse", "line", "polygon", "polyline", "text", "tspan",
           "defs", "linearGradient", "radialGradient", "stop", "clipPath", "mask", "title", "desc", "use",
           "style", "filter", "feGaussianBlur"}
RISKY_CSS = re.compile(r"url\(|@import|expression\(|\\", re.I)


def element_ok(el):
    ns, _, local = el.tag[1:].partition("}") if el.tag.startswith("{") else ("", "", el.tag)
    if ns != SVG or local not in ALLOWED:
        return False
    return local != "style" or not RISKY_CSS.search("".join(el.itertext()))


def attribute_ok(name, value):
    local = name.rpartition("}")[2].lower()
    if local.startswith("on"):
        return False
    if local == "href":
        return value.startswith("#")
    return not (local == "style" and RISKY_CSS.search(value))


data = open(sys.argv[1], "rb").read()
if re.search(rb"<!\s*(doctype|entity)", data, re.I):
    sys.exit(1)
try:
    root = ET.fromstring(data)
except ET.ParseError:
    sys.exit(1)
if root.tag != "{%s}svg" % SVG:
    sys.exit(1)
for el in root.iter():
    if not isinstance(el.tag, str) or not element_ok(el):
        sys.exit(1)
    if not all(attribute_ok(k, v) for k, v in el.attrib.items()):
        sys.exit(1)
sys.exit(0)
PY
}

# alt_text LABEL EXTRACTOR API_URL: "LABEL: VALUE" from the JSON API, else "LABEL badge".
alt_text() {
  local label="$1" extract="$2" body value
  if body="$(api_body "$3")" && value="$("$extract" "$body")"; then
    echo "$label: $value"
  else
    echo "$label badge"
  fi
}

# fetched URL FILE: the image at URL in FILE, safe to serve; else a non-zero status.
fetched() {
  download "$1" "$2" && svg_is_safe "$2"
}

# fetch_badge NAME LABEL BADGE_URL EXTRACTOR API_URL: writes NAME.svg and NAME.txt, or neither. When the
# service's image fails, the copy the published site serves now is tried with the same checks (the build
# starts clean, so that copy is the last good badge); its value cannot be confirmed, so its alt says so.
fetch_badge() {
  local name="$1" label="$2" tmp="$work/$1.svg"
  rm -f "$out/$name.svg" "$out/$name.txt"
  if fetched "$3" "$tmp"; then
    alt_text "$label" "$4" "$5" >"$out/$name.txt"
    state[$name]=fresh
    echo "fetch-badges: $(cat "$out/$name.txt")"
  elif fetched "$published/badges/$name.svg" "$tmp"; then
    echo "$label badge (value may not be current)" >"$out/$name.txt"
    state[$name]=reused
    echo "::warning::fetch-badges: $label could not be fetched fresh; the site shows the last published badge, whose value may be out of date"
  else
    warn "$label could not be fetched and the published copy is not usable"
    return 0
  fi
  cp "$tmp" "$out/$name.svg"
}

declare -A state=([scorecard]=absent [best-practices]=absent)
fetch_badge scorecard "OpenSSF Scorecard" "$scorecard_badge" score_of "$scorecard_api"
fetch_badge best-practices "OpenSSF Best Practices" "$bestpractices_badge" level_of "$bestpractices_api"

# The state of each badge for the shortcode: fresh (just downloaded), reused (the last published copy,
# its value may not be current) or absent (a text link).
jq -n --arg sc "${state[scorecard]}" --arg bp "${state[best-practices]}" '{scorecard: $sc, "best-practices": $bp}' >"$state_file.tmp"
mv "$state_file.tmp" "$state_file"
