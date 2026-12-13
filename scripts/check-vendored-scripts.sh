#!/usr/bin/env bash
# Checks the third-party scripts the built site serves itself (scripts/vendored-scripts.txt): each is
# built into PUBLIC_DIR/vendor/, its sha256 is the pinned one, and every page that loads it carries an
# integrity attribute that matches the file. It also fails when a page still loads a script from a CDN
# the pins replace (code.jquery.com, unpkg.com).
#   scripts/check-vendored-scripts.sh [PUBLIC_DIR]      (PINS=file overrides the pin list)
# Exit: 0 all match, 1 a file is missing or differs, 2 no pages.
set -euo pipefail

here="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
public="${1:-$here/../public}"
pins="${PINS:-$here/vendored-scripts.txt}"
bad=0

fail() {
  echo "check-vendored-scripts: $*" >&2
  bad=$((bad + 1))
}

# integrity_of FILE ALGORITHM: the subresource-integrity value of FILE.
integrity_of() {
  echo "$2-$(openssl dgst "-$2" -binary "$1" | base64 -w0)"
}

# check_pins_against_pages NAME FILE: every script tag that loads FILE has an integrity attribute equal to the file's.
check_integrity() {
  local name="$1" file="$2" rel tags tag want got algorithm
  rel="${file#"$public"}"
  mapfile -t tags < <(grep -rhoE "<script[^>]*src=${rel}[^>]*>" "$public" --include='*.html' | sort -u)
  ((${#tags[@]} > 0)) || { fail "no page loads ${name} (${rel})"; return; }
  for tag in "${tags[@]}"; do
    got="$(sed -nE 's/.*integrity="?(sha(256|384|512)-[A-Za-z0-9+\/=]+)"?.*/\1/p' <<<"$tag")"
    algorithm="${got%%-*}"
    [[ -n "$got" ]] || { fail "${name}: a script tag has no integrity attribute: ${tag}"; continue; }
    want="$(integrity_of "$file" "$algorithm")"
    [[ "$got" = "$want" ]] || fail "${name}: integrity ${got} does not match the file (${want})"
  done
}

[[ -n "$(find "$public" -name '*.html' -print -quit)" ]] || { echo "check-vendored-scripts: no HTML pages in $public" >&2; exit 2; }
checked=0
while read -r name version base sha256 license; do
  case "$name" in '#'* | '') continue ;; esac
  checked=$((checked + 1))
  files=()
  while IFS= read -r -d '' f; do files+=("$f"); done < <(find "$public/vendor" -name "${base}.*.js" -print0 2>/dev/null)
  if ((${#files[@]} != 1)); then
    fail "${name} ${version}: want one built ${base}.<hash>.js under vendor/, found ${#files[@]}"
    continue
  fi
  got="$(sha256sum "${files[0]}" | cut -d' ' -f1)"
  [[ "$got" = "$sha256" ]] || fail "${name} ${version}: sha256 ${got} is not the pinned ${sha256}"
  [[ -n "$license" ]] || fail "${name} ${version}: no license in the pin"
  check_integrity "$name" "${files[0]}"
done <"$pins"
((checked > 0)) || { echo "check-vendored-scripts: no script is pinned in $pins" >&2; exit 2; }
if grep -rlE '<script[^>]*src=("?)(https?:)?//(code\.jquery\.com|unpkg\.com|cdn\.jsdelivr\.net|cdnjs\.cloudflare\.com)' "$public" --include='*.html' >/dev/null; then
  fail "a page still loads a script from a CDN"
fi
((bad == 0)) || exit 1
echo "check-vendored-scripts: ${checked} vendored script(s) match their pins and integrity hashes"
