#!/usr/bin/env bash
# Installs the pinned documentation check tools (tapes/tool-versions) into BIN_DIR from their
# GitHub release archives, only the ones named, each through install_verified (sha256 checked
# before anything is installed). A tool already installed at the pinned version is left alone,
# without a download. An unknown tool exits 2. linux x86_64.
#   scripts/install-check-tools.sh BIN_DIR TOOL...     (TOOL: vale, gitleaks, lychee, reuse)
set -euo pipefail

root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
# shellcheck source=tapes/tool-versions
. "$root/tapes/tool-versions"
# shellcheck source=scripts/install-lib.sh
. "$root/scripts/install-lib.sh"
me="install-check-tools"
bin="${1:?usage: install-check-tools.sh BIN_DIR TOOL...}"
shift

# install_tool TOOL VERSION SHA256 URL MEMBER
install_tool() {
  local tool="$1" version="$2"
  if "$bin/$tool" --version 2>/dev/null | grep -qF "$version"; then
    echo "${me}: $tool $version already installed"
    return 0
  fi
  install_verified "$4" "$3" "$5" "$bin/$tool"
  echo "${me}: installed $tool $version in $bin"
}

for tool in "$@"; do
  case "$tool" in
    vale) install_tool vale "$VALE_VERSION" "$VALE_SHA256" \
      "https://github.com/vale-cli/vale/releases/download/v${VALE_VERSION}/vale_${VALE_VERSION}_Linux_64-bit.tar.gz" vale ;;
    gitleaks) install_tool gitleaks "$GITLEAKS_VERSION" "$GITLEAKS_SHA256" \
      "https://github.com/gitleaks/gitleaks/releases/download/v${GITLEAKS_VERSION}/gitleaks_${GITLEAKS_VERSION}_linux_x64.tar.gz" gitleaks ;;
    lychee) install_tool lychee "$LYCHEE_VERSION" "$LYCHEE_SHA256" \
      "https://github.com/lycheeverse/lychee/releases/download/lychee-v${LYCHEE_VERSION}/lychee-x86_64-unknown-linux-gnu.tar.gz" \
      lychee-x86_64-unknown-linux-gnu/lychee ;;
    reuse) "$root/scripts/install-reuse.sh" "$bin" ;;
    *) echo "${me}: unknown tool: $tool" >&2; exit 2 ;;
  esac
done
