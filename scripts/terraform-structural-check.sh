#!/usr/bin/env bash
#
# terraform-structural-check.sh -- structural / syntax validation that does not
# require `terraform init`:
#
#   1. `terraform fmt -check -diff` parses every HCL file in the changed
#      directories and reports syntax errors and formatting deviations without
#      modifying anything.
#   2. When a module has been initialised, `terraform validate` is also run to
#      catch structural issues that fmt cannot (duplicate resources, invalid
#      references, missing required arguments, ...).
#
# Extra arguments are forwarded to the `fmt -check` step.

set -eo pipefail

# shellcheck source=common.sh
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
source "$SCRIPT_DIR/common.sh"

resolve_repo_root
split_args_and_files "$@"
get_dirs

if [[ ${#dirs[@]} -eq 0 ]]; then
  echo "terraform-structural-check: no Terraform files found; nothing to do."
  exit 0
fi

require_tool terraform || exit 127

status=0
for dir in "${dirs[@]}"; do
  echo "==> terraform-structural-check: $dir"
  if ! (cd "$dir" && terraform fmt -check -diff "${EXTRA_ARGS[@]}"); then
    echo "     (terraform fmt -check) formatting or syntax problem in $dir" >&2
    status=1
  fi
  if [[ -d "$dir/.terraform" ]]; then
    echo "     (terraform validate) module is initialised, running validate"
    if ! (cd "$dir" && terraform validate -no-color); then
      status=1
    fi
  fi
done
exit "$status"
