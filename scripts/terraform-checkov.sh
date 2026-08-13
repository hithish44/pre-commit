#!/usr/bin/env bash
#
# terraform-checkov.sh -- runs checkov (IaC security scanner) over the
# directories containing changed Terraform files. checkov scans whole directory
# trees, so the changed directories are collapsed to their outermost roots to
# avoid scanning the same files twice.
#
# Extra arguments are forwarded to checkov, e.g. `--skip-check CKV_AWS_18`.

set -eo pipefail

# shellcheck source=common.sh
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
source "$SCRIPT_DIR/common.sh"

resolve_repo_root
split_args_and_files "$@"
get_dirs

if [[ ${#dirs[@]} -eq 0 ]]; then
  echo "terraform-checkov: no Terraform files found; nothing to do."
  exit 0
fi

require_tool checkov || exit 127

# Collapse the (sorted, unique) directory list to its outermost roots.
collapsed=()
if [[ " ${dirs[*]} " == *" . "* ]]; then
  collapsed=(".")
else
  prev=""
  for d in "${dirs[@]}"; do
    if [[ -z "$prev" || "$d" != "$prev"/* ]]; then
      collapsed+=("$d")
      prev="$d"
    fi
  done
fi

status=0
for dir in "${collapsed[@]}"; do
  echo "==> terraform-checkov: $dir"
  if ! checkov --directory "$dir" --compact "${EXTRA_ARGS[@]}"; then
    status=1
  fi
done
exit "$status"
