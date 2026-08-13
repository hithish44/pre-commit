#!/usr/bin/env bash
#
# terraform-tflint.sh -- runs tflint in every directory containing changed
# Terraform files. When a module ships a `.tflint.hcl`, the plugin registry is
# initialised first (best-effort; failures degrade to built-in rules).
#
# Extra arguments are forwarded to tflint, e.g. `--recursive`.

set -eo pipefail

# shellcheck source=common.sh
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
source "$SCRIPT_DIR/common.sh"

resolve_repo_root
split_args_and_files "$@"
get_dirs

if [[ ${#dirs[@]} -eq 0 ]]; then
  echo "terraform-tflint: no Terraform files found; nothing to do."
  exit 0
fi

require_tool tflint || exit 127

status=0
for dir in "${dirs[@]}"; do
  echo "==> terraform-tflint: $dir"
  if ! (
    cd "$dir" || exit 1
    if [[ -f ".tflint.hcl" ]]; then
      if ! tflint --init >/dev/null 2>&1; then
        echo "     [warn] 'tflint --init' failed; continuing with cached/built-in rules" >&2
      fi
    fi
    tflint "${EXTRA_ARGS[@]}"
  ); then
    status=1
  fi
done
exit "$status"
