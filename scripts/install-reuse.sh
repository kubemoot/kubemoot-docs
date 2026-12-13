#!/usr/bin/env bash
# Installs the pinned reuse tool (scripts/requirements-reuse.txt, every package pinned by hash)
# into a virtual environment under BIN_DIR/../reuse-venv and links it as BIN_DIR/reuse. A tool
# already installed at the pinned version is left alone. linux x86_64; needs python3 and libmagic.
#   scripts/install-reuse.sh BIN_DIR
set -euo pipefail

root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
bin="${1:?usage: install-reuse.sh BIN_DIR}"
req="$root/scripts/requirements-reuse.txt"
version="$(sed -n 's/^reuse==\([0-9.]*\) .*/\1/p' "$req")"
venv="$bin/../reuse-venv"

if "$bin/reuse" --version 2>/dev/null | grep -qF "version $version"; then
  echo "install-reuse: reuse $version already installed"
  exit 0
fi
mkdir -p "$bin"
python3 -m venv "$venv"
# pip first, itself pinned by hash, so the tool is installed by a known pip.
"$venv/bin/pip" install --quiet --disable-pip-version-check --require-hashes --only-binary=:all: -r "$root/scripts/requirements-pip.txt"
"$venv/bin/pip" install --quiet --disable-pip-version-check --require-hashes --only-binary=:all: -r "$req"
ln -sf "$(cd "$venv" && pwd)/bin/reuse" "$bin/reuse"
echo "install-reuse: installed reuse $version in $venv"
