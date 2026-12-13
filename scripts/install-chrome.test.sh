#!/usr/bin/env bash
# Tests scripts/install-chrome.sh with a local stub server and a fixture zip: a download that
# matches its sha256 installs and prints an executable chrome; a mismatch installs nothing and
# fails; a zip without a chrome fails; an unreachable download fails.
#   scripts/install-chrome.test.sh
set -euo pipefail

here="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=scripts/test-lib.sh
. "$here/test-lib.sh"
work="$(mktemp -d)"
trap 'stop_stubs; rm -rf "$work"' EXIT

mkdir -p "$work/serve" "$work/zipsrc/chrome-linux64" "$work/emptysrc/other"
printf '#!/bin/sh\necho fixture chrome\n' >"$work/zipsrc/chrome-linux64/chrome"
echo x >"$work/emptysrc/other/file"
(cd "$work/zipsrc" && python3 -m zipfile -c "$work/serve/good.zip" chrome-linux64)
(cd "$work/emptysrc" && python3 -m zipfile -c "$work/serve/nochrome.zip" other)
good_sha="$(sha256sum "$work/serve/good.zip" | cut -d' ' -f1)"
nochrome_sha="$(sha256sum "$work/serve/nochrome.zip" | cut -d' ' -f1)"
url=""
serve_dir "$work/serve" url

# pins NAME SHA: a pin file for the fixture.
pins() { printf 'CHROME_VERSION=1.2.3\nCHROME_SHA256=%s\n' "$2" >"$work/$1.pins"; echo "$work/$1.pins"; }
install() { env TOOL_VERSIONS="$1" CHROME_URL="${url}/$2" "$here/install-chrome.sh" "$work/$3/bin"; }

expect_status "a matching download installs an executable chrome" 0 install "$(pins ok "$good_sha")" good.zip a
expect_status "the path printed is executable" 0 test -x "$(install "$(pins ok "$good_sha")" good.zip a)"
expect_status "the path printed is absolute" 0 test "$(install "$(pins ok "$good_sha")" good.zip a | cut -c1)" = "/"
expect_status "a relative BIN_DIR still prints an absolute path" 0 test "$(cd "$work" && env TOOL_VERSIONS="$(pins ok "$good_sha")" CHROME_URL="${url}/good.zip" "$here/install-chrome.sh" a/bin | cut -c1)" = "/"
expect_status "a checksum mismatch fails" 1 install "$(pins bad 0000000000000000000000000000000000000000000000000000000000000000)" good.zip b
expect_status "a mismatch installs nothing" 1 test -e "$work/b/chrome"
expect_status "a zip without chrome fails" 1 install "$(pins nochrome "$nochrome_sha")" nochrome.zip c
expect_status "a download that fails fails" 1 install "$(pins ok2 "$good_sha")" missing.zip d

finish
