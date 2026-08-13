#!/usr/bin/env bash
#
# common.sh -- shared helpers for the terraform-pre-commit-hooks scripts.
#
# Hook scripts source this file. It intentionally does not change any shell
# options; each script sets its own `set -eo pipefail`.

# shellcheck disable=SC2034
# EXTRA_ARGS, FILES and dirs are filled/consumed across the sourced scripts.
EXTRA_ARGS=()
FILES=()

# cd into the top-level directory of the repository being linted so that the
# relative paths handed to us by pre-commit always resolve. Falls back to the
# current directory when not inside a git work tree (e.g. during tests).
resolve_repo_root() {
  local root
  root="$(git rev-parse --show-toplevel 2>/dev/null)" || return 0
  if [[ -n "$root" && -d "$root" ]]; then
    cd "$root" || return 1
  fi
}

# Returns 0 when the argument looks like a Terraform file.
is_terraform_file() {
  [[ "$1" =~ \.(tf|tfvars)(\.json)?$ ]]
}

# Given the file paths passed by pre-commit, print the unique, sorted list of
# directories that contain Terraform files.
collect_dirs() {
  local -a dirs=()
  local file dir
  for file in "$@"; do
    [[ -n "$file" ]] || continue
    is_terraform_file "$file" || continue
    dir="$(dirname -- "$file")"
    if [[ -d "$dir" ]]; then
      dirs+=("$dir")
    fi
  done
  if [[ ${#dirs[@]} -gt 0 ]]; then
    printf '%s\n' "${dirs[@]}" | sort -u
  fi
}

# Store the unique list of directories to operate on in the global `dirs`
# array. When no files were handed over, `dirs` stays empty and callers exit 0.
get_dirs() {
  dirs=()
  if [[ ${#FILES[@]} -eq 0 ]]; then
    return 0
  fi
  local d
  while IFS= read -r d; do
    dirs+=("$d")
  done < <(collect_dirs "${FILES[@]}")
}

# Split the arguments handed to a hook into:
#   EXTRA_ARGS - arguments that are not files (user-configured `args:` from the
#                hook manifest / consuming config). pre-commit places these
#                before the file list.
#   FILES      - paths that exist on disk (the files pre-commit wants checked).
split_args_and_files() {
  EXTRA_ARGS=()
  FILES=()
  local arg
  for arg in "$@"; do
    if [[ -e "$arg" ]]; then
      FILES+=("$arg")
    else
      EXTRA_ARGS+=("$arg")
    fi
  done
}

# Print a helpful error and return 127 when a required binary is missing.
require_tool() {
  local tool="$1"
  if ! command -v "$tool" >/dev/null 2>&1; then
    echo "ERROR: required tool '$tool' was not found on PATH." >&2
    echo "" >&2
    echo "The terraform pre-commit hooks expect these tools to be installed:" >&2
    echo "  - terraform  https://developer.hashicorp.com/terraform/downloads" >&2
    echo "  - tflint     https://github.com/terraform-linters/tflint/releases" >&2
    echo "  - checkov    https://www.checkov.io/" >&2
    echo "See the README for installation instructions." >&2
    return 127
  fi
}
