# Convenience targets; thin wrappers over scripts/.
SHELL := /usr/bin/env bash
.DEFAULT_GOAL := help

.PHONY: help
help: ## show this help
	@grep -hE '^[a-zA-Z_-]+:.*?## ' $(MAKEFILE_LIST) | awk 'BEGIN{FS=":.*?## "}{printf "  \033[36m%-16s\033[0m %s\n", $$1, $$2}'

.PHONY: audit prune measure
audit: ## sizes of every cargo target dir under ~/Projects
	./scripts/audit.sh
prune: ## dry run: what scripts/prune.sh would remove
	./scripts/prune.sh
measure: ## build this project under nine settings: make measure DIR=path (slow)
	./scripts/measure.sh --dir $(or $(DIR),.) -- --workspace

# The scripts the skills need are copied into each skill, so an installed skill is self-contained.
.PHONY: sync-skills check-skills install-skills
sync-skills: ## copy scripts/ into the skills that bundle them
	mkdir -p skills/efficient-rust-builds/scripts/lib skills/rust-target-cleanup/scripts/lib
	cp scripts/audit.sh scripts/measure.sh skills/efficient-rust-builds/scripts/
	cp scripts/lib/common.sh skills/efficient-rust-builds/scripts/lib/
	cp scripts/audit.sh scripts/prune.sh skills/rust-target-cleanup/scripts/
	cp scripts/lib/common.sh skills/rust-target-cleanup/scripts/lib/
check-skills: ## validate skills, and that bundled scripts match scripts/
	python3 scripts/validate-skills.py skills
	@for f in audit.sh measure.sh; do cmp -s scripts/$$f skills/efficient-rust-builds/scripts/$$f || { echo "stale: skills/efficient-rust-builds/scripts/$$f (run make sync-skills)"; exit 1; }; done
	@for f in audit.sh prune.sh; do cmp -s scripts/$$f skills/rust-target-cleanup/scripts/$$f || { echo "stale: skills/rust-target-cleanup/scripts/$$f (run make sync-skills)"; exit 1; }; done
	@for s in efficient-rust-builds rust-target-cleanup; do cmp -s scripts/lib/common.sh skills/$$s/scripts/lib/common.sh || { echo "stale lib in $$s"; exit 1; }; done
	@echo "skills are consistent"
install-skills: sync-skills ## install the skills to ~/.claude/skills
	./scripts/install-skills.sh

.PHONY: lint
lint: ## syntax-check every script
	@fail=0; for f in scripts/*.sh scripts/lib/*.sh; do bash -n "$$f" || { echo "FAIL $$f"; fail=1; }; done; \
	command -v shellcheck >/dev/null && shellcheck -S warning scripts/*.sh scripts/lib/*.sh || true; \
	test $$fail -eq 0 && echo "all scripts parse cleanly"
