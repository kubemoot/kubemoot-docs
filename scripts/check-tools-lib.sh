#!/usr/bin/env bash
# Sourced by the documentation checks: tool_bin NAME prints the path of a pinned tool
# (vale, gitleaks, lychee), installing it into .tools/bin first when it is missing or at
# another version. An override variable (VALE_BIN, GITLEAKS_BIN, LYCHEE_BIN) names a binary
# to use as it is, for a developer host that has its own; one that is not executable is an
# error (status 2), never a silent pass.

tool_bin() {
  local tool="$1" override root
  override="${tool^^}_BIN"
  if [[ -n "${!override:-}" ]]; then
    [[ -x "${!override}" ]] || {
      echo "check-tools: ${override}=${!override} is not an executable file" >&2
      return 2
    }
    echo "${!override}"
    return 0
  fi
  root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
  "$root/scripts/install-check-tools.sh" "$root/.tools/bin" "$tool" >&2
  echo "$root/.tools/bin/$tool"
}
