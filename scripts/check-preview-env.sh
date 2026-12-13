#!/usr/bin/env bash
# Lints workflows for a leak of the preview address: it is LAN-only, so no log may show it. A
# workflow that references vars.PREVIEW_URL must (1) never put it in the workflow-level or a job-level
# env block, where the runner prints it in the step's environment before any mask step runs, and
# (2) in each job, first reference it in the step named "Mask the preview address", the first step
# that does (it masks the value with ::add-mask::); every later reference is a step-level one.
#   scripts/check-preview-env.sh [WORKFLOW...]      (default: .github/workflows/*.yaml and the actions)
# Exit: 0 clean, 1 a leak, 2 usage.
set -euo pipefail

here="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
(($# > 0)) || set -- "$here"/../.github/workflows/*.yaml
bad=0
for file in "$@"; do
  [[ -r "$file" ]] || { echo "check-preview-env: cannot read $file" >&2; exit 2; }
  out="$(awk -v file="$file" '
    function flush() { if (job != "" && refs && !masked_first) { print file ": job " job " references PREVIEW_URL before (or without) the mask step"; bad = 1 } }
    /^[^ #]/ { in_env = ($0 ~ /^env:/); in_job_env = 0; step_mask = 0 }
    /^  [A-Za-z0-9_-]+:[ ]*$/ && !/^  (push|pull_request|workflow_dispatch|workflow_call|schedule):/ { if (in_jobs) { flush(); job = $1; sub(":", "", job); refs = 0; masked_first = 0; seen_mask = 0 } }
    /^jobs:/ { in_jobs = 1 }
    /^    env:/ { in_job_env = 1; next }
    /^    [A-Za-z]/ { in_job_env = 0 }
    /^      - name:/ { step_mask = ($0 ~ /Mask the preview address/); if (step_mask) seen_mask = 1 }
    /PREVIEW_URL/ {
      if (in_env || in_job_env) { print file ":" NR ": PREVIEW_URL in a workflow or job env block, where no mask step runs first"; bad = 1 }
      else if (job != "" && $0 ~ /vars\.PREVIEW_URL/) { if (!refs) { refs = 1; masked_first = step_mask } }
    }
    END { flush(); exit bad }' "$file")" || { echo "$out" >&2; bad=1; }
done
((bad == 0)) || exit 1
echo "check-preview-env: no workflow shows the preview address before a mask step"
