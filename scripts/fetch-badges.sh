#!/usr/bin/env bash
# Downloads the two OpenSSF badges of the landing and community pages once per build, so the site
# serves them itself and a visitor's browser loads no image from another host. The files are the
# services' own badge images (not redrawn, so they never look like an imitation and follow the
# services' look):
#   assets/badges/scorecard.svg       api.scorecard.dev, following its redirect
#   assets/badges/best-practices.svg  bestpractices.dev
# and next to each an NAME.txt holding the alt text, with the live value read from the service's
# JSON API ("OpenSSF Scorecard: 7.5"), or the generic "OpenSSF Scorecard badge" when that fails.
# A download is untrusted: it is kept only when its content type is image/svg+xml, it is under
# 32 KiB, it parses as XML with an svg root, and it holds no script, foreignObject, frame, DOCTYPE
# or entity, no on* attribute, and no href or url() that leaves the file. The image changes with
# the score, so nothing is pinned by hash. On any failure no file is written, a ::warning:: is
# printed, and the exit is 0: layouts/shortcodes/badge.html then shows a plain text link.
#   scripts/fetch-badges.sh [OUT_DIR]     (default assets/badges)
#   SCORECARD_BADGE_URL, BESTPRACTICES_BADGE_URL, SCORECARD_URL and BESTPRACTICES_URL override the
#   endpoints and BADGE_PROTO the allowed schemes (default =https); the tests serve localhost stubs.
# Exit: 0 always for a service problem, 2 for a missing tool.
set -euo pipefail

here="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
out="${1:-$here/../assets/badges}"
proto="${BADGE_PROTO:-=https}"
max_bytes=32768
scorecard_badge="${SCORECARD_BADGE_URL:-https://api.scorecard.dev/projects/github.com/kubemoot/kubemoot/badge}"
bestpractices_badge="${BESTPRACTICES_BADGE_URL:-https://www.bestpractices.dev/projects/15226/badge}"
scorecard_api="${SCORECARD_URL:-https://api.scorecard.dev/projects/github.com/kubemoot/kubemoot}"
bestpractices_api="${BESTPRACTICES_URL:-https://www.bestpractices.dev/projects/15226.json}"

for tool in curl jq awk python3; do
  command -v "$tool" >/dev/null || { echo "fetch-badges: $tool is required" >&2; exit 2; }
done
mkdir -p "$out"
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

# download URL FILE: the image into FILE when the content type is image/svg+xml, else a non-zero status.
download() {
  local type
  type="$(curl --fail --silent --location --max-time 20 --max-redirs 3 --proto "$proto" --proto-redir "$proto" \
    --max-filesize "$max_bytes" --output "$2" --write-out '%{content_type}' "$1" 2>/dev/null)" || return 1
  type="$(tr '[:upper:]' '[:lower:]' <<<"$type")"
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
import sys
import xml.etree.ElementTree as ET
try:
    root = ET.parse(sys.argv[1]).getroot()
except ET.ParseError:
    sys.exit(1)
sys.exit(0 if root.tag == "{http://www.w3.org/2000/svg}svg" else 1)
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

# fetch_badge NAME LABEL BADGE_URL EXTRACTOR API_URL: writes NAME.svg and NAME.txt, or neither.
fetch_badge() {
  local name="$1" label="$2" tmp="$work/$1.svg"
  rm -f "$out/$name.svg" "$out/$name.txt"
  download "$3" "$tmp" || { warn "$label could not be downloaded as an SVG image"; return 0; }
  svg_is_safe "$tmp" || { warn "$label was refused because the image is not a plain SVG"; return 0; }
  alt_text "$label" "$4" "$5" >"$out/$name.txt"
  cp "$tmp" "$out/$name.svg"
  echo "fetch-badges: $(cat "$out/$name.txt")"
}

fetch_badge scorecard "OpenSSF Scorecard" "$scorecard_badge" score_of "$scorecard_api"
fetch_badge best-practices "OpenSSF Best Practices" "$bestpractices_badge" level_of "$bestpractices_api"
