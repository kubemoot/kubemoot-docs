#!/usr/bin/env bash
# Installs the pinned vhs and ttyd (tapes/tool-versions) into BIN_DIR from their GitHub
# release tags through install_verified, which fails unless each download matches its pinned
# sha256. linux x86_64. ffmpeg is not installed here; use the system package manager.
#   scripts/install-tape-tools.sh [BIN_DIR]     (default ./.tools/bin)
set -euo pipefail

root="$(cd "$(dirname "$0")/.." && pwd)"
# shellcheck source=tapes/tool-versions
. "$root/tapes/tool-versions"
# shellcheck source=scripts/install-lib.sh
. "$root/scripts/install-lib.sh"
bin="${1:-$root/.tools/bin}"

vhs_dir="vhs_${VHS_VERSION}_Linux_x86_64"
install_verified "https://github.com/charmbracelet/vhs/releases/download/v${VHS_VERSION}/${vhs_dir}.tar.gz" \
  "$VHS_SHA256" "${vhs_dir}/vhs" "$bin/vhs"
install_verified "https://github.com/tsl0922/ttyd/releases/download/${TTYD_VERSION}/ttyd.x86_64" \
  "$TTYD_SHA256" "" "$bin/ttyd"

echo "installed vhs ${VHS_VERSION} and ttyd ${TTYD_VERSION} in ${bin}"
