#!/usr/bin/env bash
# Installs the pinned documentation check tools (scripts/tool-versions) into BIN_DIR from
# their GitHub release archives, only the ones named, and fails unless each download matches
# its pinned sha256. A tool already installed at the pinned version is left alone. linux x86_64.
#   scripts/install-check-tools.sh BIN_DIR TOOL...     (TOOL: vale, gitleaks, lychee)
set -euo pipefail

root="$(cd "$(dirname "$0")/.." && pwd)"
# shellcheck source=scripts/tool-versions
. "$root/scripts/tool-versions"
me="install-check-tools"
bin="${1:?usage: install-check-tools.sh BIN_DIR TOOL...}"
shift
mkdir -p "$bin"
work="$(mktemp -d)"
trap 'rm -rf "$work"' EXIT

# install_tool TOOL VERSION SHA256 URL ARCHIVE_PATH_OF_BINARY
install_tool() {
  local tool="$1" version="$2" sha="$3" url="$4" member="$5" archive="$work/$1.tar.gz"
  if "$bin/$tool" --version 2>/dev/null | grep -qF "$version"; then
    echo "${me}: $tool $version already installed"
    return 0
  fi
  curl -fsSL -o "$archive" "$url"
  echo "$sha  $archive" | sha256sum --check --status || {
    echo "${me}: checksum mismatch for $tool $version" >&2
    return 1
  }
  tar -xzf "$archive" -C "$work" "$member"
  install -m 0755 "$work/$member" "$bin/$tool"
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
    *) echo "${me}: unknown tool: $tool" >&2; exit 2 ;;
  esac
done
