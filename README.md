# Terraform Pre-Commit Hooks

Centralized, reusable [pre-commit](https://pre-commit.com/) hooks that standardize
Terraform formatting, structural/syntax checking, validation, linting and
security scanning across all of your repositories.

Maintain the hooks once in this repository, then consume them from any Terraform
repository with a few lines of YAML. No per-repository hook maintenance required.

## Features

- **`terraform-fmt`** – auto-format `.tf` / `.tfvars` files with `terraform fmt`
- **`terraform-structural-check`** – syntax/structure check that does **not** require `terraform init` and never modifies files
- **`terraform-validate`** – run `terraform validate` per module
- **`terraform-tflint`** – lint Terraform code with `tflint`
- **`terraform-checkov`** – scan Terraform code for security/compliance issues with `checkov`
- Module-aware: multiple Terraform modules/directories in one repository are all handled
- Skips cleanly when no Terraform files exist
- Proper non-zero exit codes and developer-friendly error messages
- No silent modification of files (only `terraform-fmt` intentionally formats in place)

## Repository layout

```text
terraform-pre-commit-hooks/
├── .pre-commit-hooks.yaml        # Hook manifest consumed by pre-commit
├── .pre-commit-config.yaml       # This repo's own config (dogfooding + reference)
├── README.md
├── LICENSE
├── Makefile
├── scripts/
│   ├── common.sh                 # Shared helpers (file/dir discovery, tool checks)
│   ├── terraform-fmt.sh
│   ├── terraform-structural-check.sh
│   ├── terraform-validate.sh
│   ├── terraform-tflint.sh
│   └── terraform-checkov.sh
├── tests/
│   ├── fixtures/                 # Purpose-built good / broken modules
│   └── test-hooks.sh             # Self-contained bash test suite
└── .github/
    └── workflows/
        └── ci.yaml
```

## Prerequisites

| Tool          | Minimum version | Notes |
|---------------|-----------------|-------|
| Terraform     | 1.2+ (tested on 1.9.x) | `terraform init` must have been run for `terraform-validate` to do full validation |
| tflint        | 0.50+           | Optional – only needed for the `terraform-tflint` hook |
| checkov       | 3.x             | Optional – only needed for the `terraform-checkov` hook |
| pre-commit    | 3.x+            | Python package, `pip install pre-commit` |
| bash + git    | any recent      | The hooks are shell scripts; Linux/macOS and WSL/Git Bash on Windows |

Install the Terraform toolchain, e.g.:

```bash
# macOS
brew install terraform tflint
pipx install checkov
pip install pre-commit

# Linux (see official installers for the latest versions)
curl -fsSL https://releases.hashicorp.com/terraform/1.9.8/terraform_1.9.8_linux_amd64.zip -o /tmp/tf.zip
# ... or use tfenv, asdf, your distro package manager, etc.
```

> Windows: use WSL or Git Bash. The hooks themselves are bash scripts and are
> tested on Linux and macOS.

## Quick start

Add the following to your existing `.pre-commit-config.yaml`:

```yaml
repos:
  - repo: https://github.com/<your-org>/terraform-pre-commit-hooks
    rev: v1.0.0
    hooks:
      - id: terraform-fmt
      - id: terraform-structural-check
      - id: terraform-validate
      - id: terraform-tflint
      - id: terraform-checkov
```

Then:

```bash
pre-commit install          # install the git hook
pre-commit run --all-files  # run every hook once against the whole repository
```

That is all a consuming repository needs. Hooks are versioned with git tags
(`v1.0.0`, `v1.1.0`, ...) so each repo can pin an exact, stable revision.

## Available hooks

| Hook id | Runs | Modifies files | Requires `terraform init` | Requires network |
|---------|------|----------------|---------------------------|------------------|
| `terraform-fmt` | `terraform fmt` per directory | **Yes** (that's its job) | No | No |
| `terraform-structural-check` | `terraform fmt -check -diff` (+ `terraform validate` when initialized) | No | Only for the validate part | No |
| `terraform-validate` | `terraform validate` per module | No | Yes (uninitialized modules are skipped) | No |
| `terraform-tflint` | `tflint` per module (runs `tflint --init` when a `.tflint.hcl` is present) | No | No | Only for plugin init |
| `terraform-checkov` | `checkov --directory ...` on the outermost changed directories | No | No | No |

All hooks:

- Receive only the files pre-commit matched (`.tf`, `.tfvars`, `.tf.json`, `.tfvars.json`),
- Collapse them into the unique set of directories they belong to and operate on each directory (this is what makes multiple modules "just work"),
- Exit `0` when nothing was found to check,
- Exit non-zero with visible tool output when a check fails.

## Configuration

Hooks are intentionally thin wrappers. Anything you can pass to the underlying
tool can be forwarded by adding `args:` in the consuming config, because pre-commit
places `args` before the file list and the scripts forward them.

```yaml
repos:
  - repo: https://github.com/<your-org>/terraform-pre-commit-hooks
    rev: v1.0.0
    hooks:
      - id: terraform-checkov
        args: ["--skip-check", "CKV_AWS_18,CKV_AWS_21"]   # fine-tune which checks run
      - id: terraform-tflint
        args: ["--recursive"]                              # lint nested modules too
      - id: terraform-fmt
        args: ["-recursive=true"]                          # format subdirectories
      - id: terraform-validate
        args: ["-compact-warnings=true"]
```

> `terraform-structural-check` is the non-mutating counterpart of
> `terraform-fmt`. Put `terraform-fmt` first in your config: it rewrites the
> files, then `terraform-structural-check` (which runs `fmt -check`) verifies
> the result. Note that the hooks **do not** have to be ordered for correctness –
> just for the nicest DX.

### Custom tflint rules

Add a `.tflint.hcl` at the root of each module. The hook will automatically run
`tflint --init` (best-effort) and then `tflint` with your rules:

```hcl
plugin "aws" {
  enabled = true
  version = "0.30.0"
  source  = "github.com/terraform-linters/tflint-ruleset-aws"
}

rule "terraform_required_version" {
  enabled = true
}
```

### Disabling individual checks (checkov)

Add `--skip-check` to the hook's `args` as shown above, or maintain a
`.checkov.yaml` baseline in your repository.

## Pinning versions & upgrading

- Each release is tagged (`v1.0.0`, ...). The `rev:` in your config pins an exact version — never float on `main`.
- To upgrade, update the `rev` and re-run the hooks, or let pre-commit do it:

```bash
pre-commit autoupdate --repo https://github.com/<your-org>/terraform-pre-commit-hooks
```

- Review what changed between tags in this repository's release notes/CHANGELOG before bumping in a large fleet of repos.

## Running hooks locally

```bash
pre-commit run --all-files              # every hook, every matching file
pre-commit run                          # every hook, only staged files
pre-commit run terraform-validate       # a single hook, staged files
pre-commit run terraform-checkov --all-files
pre-commit run --files modules/networking/main.tf   # one specific file
```

Use `make test` / `make lint` in this repository to validate the hooks themselves
(see `Makefile`).

## Skipping an individual hook

When a hook is genuinely not applicable (for example checkov on a throwaway
experiment branch), skip it via the `SKIP` environment variable rather than
deleting it from the config:

```bash
SKIP=terraform-checkov pre-commit run --all-files
SKIP=terraform-checkov,terraform-tflint git commit -m "wip"
```

This keeps the centralized config intact while allowing one-off exceptions.

## Troubleshooting

| Symptom | Cause / fix |
|---------|-------------|
| `ERROR: required tool 'terraform' was not found on PATH` | The tool is not installed or not on `PATH`. Install it (see Prerequisites). The hooks do **not** bundle or auto-install Terraform binaries. |
| `terraform-validate` prints `skipping ... not initialised` | `terraform validate` needs `terraform init` to have run. Run `terraform init` in that module. Uninitialized modules are deliberately skipped rather than failed. |
| `terraform-fmt` says `files were modified by this hook` | Expected – fmt is an auto-formatter. It rewrote files in place; review and `git add` the formatted files, then commit again. |
| `terraform-structural-check` fails on formatting | It runs `fmt -check` (no writes). Run `terraform-fmt` once (or `terraform fmt` manually), then re-run. |
| `tflint` fails with plugin/rule errors | The module's `.tflint.hcl` needs its plugins fetched. The hook tries `tflint --init` automatically; check network access / `tflint --init` manually. |
| A hook never runs (says "No files were matched") | The changed files don't match the hook's `files` pattern, or are excluded. Hooks match `.tf`, `.tfvars`, `.tf.json`, `.tfvars.json`. |
| `checkov` is slow on large repos | It scans whole directories. Prefer `pre-commit run terraform-checkov` on staged files only, and add `--skip-check` for noisy rules. |
| `pre-commit` warns the `script` language is not supported on Windows | Use WSL or Git Bash on Windows. |
| Hooks run but exit `127` | A required binary is missing (see the first row). |

## Contributing

1. Fork the repository and create a feature branch.
2. Add your hook:
   - Write a portable `scripts/your-hook.sh` (sourced from `scripts/common.sh`) that handles 0-files, multiple modules, proper exit codes, and forwards extra args.
   - Register it in `.pre-commit-hooks.yaml` (`language: script`).
3. Add fixtures under `tests/fixtures/` (a valid and a broken module) and a test case in `tests/test-hooks.sh`.
4. Make the scripts executable before committing:
   ```bash
   chmod +x scripts/*.sh tests/test-hooks.sh
   ```
5. Validate locally:
   ```bash
   make lint     # shellcheck + manifest/config validation
   make test     # runs the test suite (needs terraform, tflint, checkov)
   ```
6. Commit with a clear message and open a PR. CI runs shellcheck, the test
   suite, and the repository's own pre-commit config.
7. Releases are cut by tagging (`git tag v1.1.0 && git push --tags`) so consuming
   repositories can pin the new revision.

## License

[MIT](LICENSE)
