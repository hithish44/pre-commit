SHELL := bash

.PHONY: help install test shellcheck validate lint fmt autoupdate

help: ## Show this help
	@grep -E '^[a-zA-Z_-]+:.*?## ' $(MAKEFILE_LIST) | awk 'BEGIN {FS = ":.*?## "}; {printf "  %-12s %s\n", $$1, $$2}'

install: ## Install the pre-commit git hook (requires pre-commit)
	pre-commit install

test: ## Run the hook test suite (requires terraform, tflint, checkov)
	bash tests/test-hooks.sh

shellcheck: ## Lint all shell scripts (requires shellcheck)
	shellcheck scripts/*.sh tests/*.sh

validate: ## Validate pre-commit manifests (requires pre-commit)
	pre-commit validate-manifest .pre-commit-hooks.yaml
	pre-commit validate-config .pre-commit-config.yaml

lint: validate shellcheck ## Run all static checks

fmt: ## Auto-format shell scripts with shfmt, if available
	@if command -v shfmt >/dev/null 2>&1; then shfmt -w scripts/*.sh tests/*.sh; else echo "shfmt not installed; skipping"; fi

autoupdate: ## Update pinned pre-commit hook revisions (requires pre-commit)
	pre-commit autoupdate
