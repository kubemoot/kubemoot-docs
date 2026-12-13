#!/usr/bin/env bash
# REUSE lint (reuse.software): every file of the repository declares its license and copyright, by
# a header or by REUSE.toml, and every license used has its text in LICENSES/. The documentation
# is CC-BY-4.0, the code and brand copies Apache-2.0, the IBM Plex fonts OFL-1.1. The reuse tool is pinned by hash (scripts/requirements-reuse.txt).
#   scripts/check-reuse.sh [REPO_DIR]
# Exit: 0 compliant, 1 not compliant, 2 the tool could not run.
set -euo pipefail

here="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=scripts/check-tools-lib.sh
. "$here/check-tools-lib.sh"
repo="${1:-$here/..}"
reuse="$(tool_bin reuse)" || exit 2
rc=0
"$reuse" --root "$repo" lint || rc=$?
case "$rc" in
  0) ;;
  1) echo "check-reuse: the repository is not REUSE compliant (see above)" >&2; exit 1 ;;
  *) echo "check-reuse: reuse failed with exit status $rc" >&2; exit 2 ;;
esac
