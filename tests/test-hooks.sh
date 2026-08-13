#!/usr/bin/env bash
#
# test-hooks.sh -- self-contained test suite for the hook scripts.
#
# Runs the hooks against purpose-built fixtures and asserts exit codes and side
# effects. Tests that need a tool that is not installed are skipped (and
# reported) rather than failing, so the suite can be run on a laptop without
# the full Terraform toolchain.
#
# Usage: bash tests/test-hooks.sh

set -eo pipefail

TESTS_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "$TESTS_DIR/.." && pwd)"
SCRIPTS="$REPO_ROOT/scripts"
FIXTURES="$TESTS_DIR/fixtures"

WORK="$(mktemp -d "${TMPDIR:-/tmp}/tfhooks.XXXXXX")"
trap 'rm -rf "$WORK"' EXIT

cp -R "$FIXTURES"/. "$WORK/"

PASS=0
FAIL=0
SKIP=0

have() { command -v "$1" >/dev/null 2>&1; }

# run_case <label> <expected_exit> <cmd...>
run_case() {
  local label="$1" expected="$2"
  shift 2
  local out="$WORK/out.log"
  set +e
  "$@" >"$out" 2>&1
  local got=$?
  set -e
  if [[ "$got" -eq "$expected" ]]; then
    PASS=$((PASS + 1))
    echo "ok   - $label"
  else
    FAIL=$((FAIL + 1))
    echo "FAIL - $label (expected exit $expected, got $got)"
    sed 's/^/       | /' "$out"
  fi
}

# assert_contains <label> <needle> <file>
assert_contains() {
  if grep -q -- "$2" "$3" 2>/dev/null; then
    PASS=$((PASS + 1))
    echo "ok   - $1"
  else
    FAIL=$((FAIL + 1))
    echo "FAIL - $1 (missing: $2 in $3)"
  fi
}

# assert_same <label> <file_a> <file_b>
assert_same() {
  if cmp -s "$2" "$3"; then
    PASS=$((PASS + 1))
    echo "ok   - $1"
  else
    FAIL=$((FAIL + 1))
    echo "FAIL - $1 (files differ: $2 vs $3)"
  fi
}

echo "== no Terraform files passed (must exit 0) =="
run_case "fmt: no files" 0 bash "$SCRIPTS/terraform-fmt.sh"
run_case "structural: no files" 0 bash "$SCRIPTS/terraform-structural-check.sh"
run_case "validate: no files" 0 bash "$SCRIPTS/terraform-validate.sh"
run_case "tflint: no files" 0 bash "$SCRIPTS/terraform-tflint.sh"
run_case "checkov: no files" 0 bash "$SCRIPTS/terraform-checkov.sh"

echo "== terraform-structural-check / terraform fmt / terraform validate (need terraform) =="
if have terraform; then
  run_case "structural: passes well-formed, uninitialised module" 0 bash "$SCRIPTS/terraform-structural-check.sh" "$WORK/good-module/main.tf"
  run_case "structural: fails on invalid HCL" 1 bash "$SCRIPTS/terraform-structural-check.sh" "$WORK/bad-module/main.tf"
  run_case "structural: flags unformatted file" 1 bash "$SCRIPTS/terraform-structural-check.sh" "$WORK/unformatted/main.tf"
  assert_contains "structural: did not modify the unformatted file" 'required_version="~> 1.9"' "$WORK/unformatted/main.tf"

  run_case "fmt: leaves well-formatted module untouched" 0 bash "$SCRIPTS/terraform-fmt.sh" "$WORK/good-module/main.tf"
  assert_same "fmt: well-formatted module byte-identical" "$WORK/good-module/main.tf" "$FIXTURES/good-module/main.tf"
  run_case "fmt: handles multiple modules in one run" 0 bash "$SCRIPTS/terraform-fmt.sh" "$WORK/good-module/main.tf" "$WORK/tflint-module/main.tf"
  assert_contains "fmt: processed good-module" "good-module" "$WORK/out.log"
  assert_contains "fmt: processed tflint-module" "tflint-module" "$WORK/out.log"
  run_case "fmt: reformats unformatted file" 0 bash "$SCRIPTS/terraform-fmt.sh" "$WORK/unformatted/main.tf"
  assert_contains "fmt: unformatted file was rewritten" 'required_version = "~> 1.9"' "$WORK/unformatted/main.tf"
  run_case "fmt: fails on invalid HCL" 1 bash "$SCRIPTS/terraform-fmt.sh" "$WORK/bad-module/main.tf"

  run_case "validate: skips uninitialised module (exit 0)" 0 bash "$SCRIPTS/terraform-validate.sh" "$WORK/good-module/main.tf"
  assert_contains "validate: printed 'not initialised' note" "not initialised" "$WORK/out.log"

  # Real init in the temp copies (provider-free modules => offline safe).
  (cd "$WORK/good-module" && terraform init -input=false -backend=false >/dev/null 2>&1)
  (cd "$WORK/bad-struct-module" && terraform init -input=false -backend=false >/dev/null 2>&1)

  run_case "validate: passes after terraform init" 0 bash "$SCRIPTS/terraform-validate.sh" "$WORK/good-module/main.tf"
  run_case "validate: fails on invalid reference" 1 bash "$SCRIPTS/terraform-validate.sh" "$WORK/bad-struct-module/main.tf"
  run_case "validate: bad-module still skipped (not initialised)" 0 bash "$SCRIPTS/terraform-validate.sh" "$WORK/bad-module/main.tf"
else
  SKIP=$((SKIP + 14))
  echo "skip - fmt / structural / validate tests (terraform not installed)"
fi

echo "== tflint =="
if have tflint; then
  run_case "tflint: reports enabled rule violation" 1 bash "$SCRIPTS/terraform-tflint.sh" "$WORK/tflint-module/main.tf"
else
  SKIP=$((SKIP + 1))
  echo "skip - tflint test (tflint not installed)"
fi

echo "== checkov =="
if have checkov; then
  run_case "checkov: reports security findings" 1 bash "$SCRIPTS/terraform-checkov.sh" "$WORK/checkov-module/main.tf"
else
  SKIP=$((SKIP + 1))
  echo "skip - checkov test (checkov not installed)"
fi

echo ""
echo "Tests: $PASS passed, $FAIL failed, $SKIP skipped."
[[ "$FAIL" -eq 0 ]]
