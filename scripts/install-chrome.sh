#!/usr/bin/env bash
# Installs the pinned Chrome for Testing (tapes/tool-versions: CHROME_VERSION) with
# @puppeteer/browsers (pinned by scripts/staging-tools/package-lock.json) under BIN_DIR/../chrome
# and prints the path of the chrome binary. An already installed version is not downloaded again.
#   scripts/install-chrome.sh BIN_DIR
set -euo pipefail

root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
# shellcheck source=tapes/tool-versions
. "$root/tapes/tool-versions"
dest="${1:?usage: install-chrome.sh BIN_DIR}/../chrome"
mkdir -p "$dest"
(cd "$root/scripts/staging-tools" && npx --no-install browsers install "chrome@${CHROME_VERSION}" --path "$(cd "$dest" && pwd)" >&2)
find "$dest" -name chrome -type f -perm -u+x | head -n 1
