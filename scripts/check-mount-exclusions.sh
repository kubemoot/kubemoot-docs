#!/usr/bin/env bash
# Checks that the pages hugo.toml excludes from the component docs mount are absent from the built site: the
# agent instructions (CLAUDE.md, at any depth) and the mount's README.md are repository files, not documentation.
# Hugo 0.166 changed how `**/` matches a top-level file, which published docs/claude/ with no warning.
#   scripts/check-mount-exclusions.sh PUBLIC_DIR
# Exit: 0 none of them published, 1 one is published, 2 a run error.
set -euo pipefail

public="${1:?usage: check-mount-exclusions.sh PUBLIC_DIR}"
[[ -d "${public}/docs" ]] || { echo "check-mount-exclusions: ${public}/docs is not a built site" >&2; exit 2; }

mapfile -t found < <(find "${public}/docs" \( -ipath '*/claude/index.html' -o -path "${public}/docs/readme/index.html" \) | sort)
if ((${#found[@]} > 0)); then
  printf 'check-mount-exclusions: published although hugo.toml excludes it: %s\n' "${found[@]}" >&2
  exit 1
fi
echo "check-mount-exclusions: no CLAUDE.md or README.md page of the mount is published"
