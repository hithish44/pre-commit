#!/usr/bin/env bash
#
# terraform-fmt.sh -- runs `terraform fmt` in every directory containing
# changed Terraform files.
#
# NOTE: this hook is an auto-formatter: it rewrites files in place. Stage the
# formatted output (pre-commit will tell you when files were modified). If you
# only want to verify formatting without modifying anything, use
# `terraform-structural-check`.
#
# Extra arguments (via `args:` in the hook manifest) are forwarded to
# `terraform fmt`, e.g. `-recursive=true`.

set -eo pipefail

# shellcheck source=common.sh
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
source "$SCRIPT_DIR/common.sh"

resolve_repo_root
split_args_and_files "$@"
get_dirs

if [[ ${#dirs[@]} -eq 0 ]]; then
  echo "terraform-fmt: no Terraform files found; nothing to do."
  exit 0
fi

require_tool terraform || exit 127

status=0
for dir in "${dirs[@]}"; do
  echo "==> terraform fmt: $dir"
  if ! (cd "$dir" && terraform fmt "${EXTRA_ARGS[@]}"); then
    status=1
  fi
done
exit "$status"
