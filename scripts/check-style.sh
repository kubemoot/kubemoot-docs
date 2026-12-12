#!/usr/bin/env bash
# Checks the house writing style with Vale (pinned in scripts/tool-versions) and the
# Kubemoot style in .vale/styles/Kubemoot: no em or en dashes, no hedge words, the brand
# names, and no "production-grade" or "master". A finding of level error fails the check;
# the "accelerator rather than GPU" rule is a warning, because naming a device is allowed.
# Code (fenced blocks and inline code) and front matter are skipped by Vale.
#   scripts/check-style.sh [PATH...]     (default: content)
set -euo pipefail

here="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
root="$(cd "$here/.." && pwd)"
# shellcheck source=scripts/check-tools-lib.sh
. "$here/check-tools-lib.sh"

vale="$(tool_bin vale)"
(($# > 0)) || set -- content

cd "$root"
rc=0
"$vale" --config=.vale.ini --no-wrap "$@" || rc=$?
if ((rc != 0)); then
  echo "check-style: style errors found (see above)" >&2
fi
exit "$rc"
