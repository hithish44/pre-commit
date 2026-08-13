#!/usr/bin/env bash
#
# terraform-validate.sh -- runs `terraform validate` in every directory
# containing changed Terraform files. Modules that have not been initialised
# (no `.terraform/` directory) are skipped with a note, because
# `terraform validate` requires `terraform init` to have run:
#
#     terraform init
#
# Extra arguments are forwarded to `terraform validate`.

set -eo pipefail

# shellcheck source=common.sh
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
source "$SCRIPT_DIR/common.sh"

resolve_repo_root
split_args_and_files "$@"
get_dirs

if [[ ${#dirs[@]} -eq 0 ]]; then
  echo "terraform-validate: no Terraform files found; nothing to do."
  exit 0
fi

require_tool terraform || exit 127

status=0
for dir in "${dirs[@]}"; do
  if [[ ! -d "$dir/.terraform" ]]; then
    echo "==> terraform-validate: skipping $dir (not initialised; run 'terraform init' first)"
    continue
  fi
  echo "==> terraform-validate: $dir"
  if ! (cd "$dir" && terraform validate -no-color "${EXTRA_ARGS[@]}"); then
    status=1
  fi
done
exit "$status"
