#!/usr/bin/env bash
# Installs the pinned Chrome for Testing (tapes/tool-versions: CHROME_VERSION, CHROME_SHA256 of the
# linux64 zip) under BIN_DIR/../chrome and prints the absolute path of the chrome binary. Nothing is
# installed unless the download matches its sha256; an install that leaves no executable chrome
# fails. An already installed version is not downloaded again.
#   scripts/install-chrome.sh BIN_DIR
# Env: TOOL_VERSIONS (the pin file) and CHROME_URL (the zip) override the defaults, for the tests.
# Exit: 0 the path on standard output, 1 the download failed or did not match, 2 usage.
set -euo pipefail

root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
# shellcheck source=tapes/tool-versions
. "${TOOL_VERSIONS:-$root/tapes/tool-versions}"
bin="${1:?usage: install-chrome.sh BIN_DIR}"
url="${CHROME_URL:-https://storage.googleapis.com/chrome-for-testing-public/${CHROME_VERSION}/linux64/chrome-linux64.zip}"
dest="${bin}/../chrome/${CHROME_VERSION}"
chrome="${dest}/chrome-linux64/chrome"

if [[ ! -x "$chrome" ]]; then
  work="$(mktemp -d)"
  trap 'rm -rf "$work"' EXIT
  curl -fsSL -o "$work/chrome.zip" "$url" || { echo "install-chrome: download failed" >&2; exit 1; }
  echo "${CHROME_SHA256}  ${work}/chrome.zip" | sha256sum --check --status || { echo "install-chrome: checksum mismatch for the Chrome download" >&2; exit 1; }
  rm -rf "$dest"
  mkdir -p "$dest"
  python3 -m zipfile -e "$work/chrome.zip" "$dest"
  chmod -R u+x "${dest}/chrome-linux64"
fi
[[ -x "$chrome" ]] || { echo "install-chrome: the install left no executable chrome" >&2; exit 1; }
# Absolute: chrome-launcher and Puppeteer run from other directories and reject a relative path.
realpath "$chrome"
