#!/usr/bin/env bash
# Checks that Docsy is a direct requirement of the site: go.mod requires the theme module that hugo.toml
# imports, without `// indirect`. The Go module updater treats an indirect requirement as a dependency of a
# dependency and bumps it only for security fixes, so a Docsy marked indirect is never kept current.
#   scripts/check-go-mod.sh [REPO_DIR]
# Exit: 0 direct, 1 missing or indirect, 2 a run error.
set -euo pipefail

dir="${1:-$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)}"
[[ -f "${dir}/go.mod" && -f "${dir}/hugo.toml" ]] || { echo "check-go-mod: no go.mod and hugo.toml in ${dir}" >&2; exit 2; }

mapfile -t imports < <(sed -n 's/^[[:space:]]*path = "\(github.com\/[^"]*docsy[^"]*\)".*/\1/p' "${dir}/hugo.toml")
((${#imports[@]} > 0)) || { echo "check-go-mod: hugo.toml imports no Docsy module" >&2; exit 1; }
for module in "${imports[@]}"; do
  line="$(grep -E "^[[:space:]]*(require[[:space:]]+)?${module//./\\.}[[:space:]]+v" "${dir}/go.mod" || true)"
  [[ -n "$line" ]] || { echo "check-go-mod: go.mod does not require ${module}, which hugo.toml imports" >&2; exit 1; }
  [[ "$line" != *"// indirect"* ]] || { echo "check-go-mod: ${module} is marked // indirect in go.mod; make it a direct requirement" >&2; exit 1; }
done
echo "check-go-mod: ${imports[*]} is a direct requirement"
