LOCAL_IMAGE ?= gotty-docker:local
IMAGE ?= modenaf360/gotty-docker
LEGACY_IMAGE ?= modenaf360/gotty
GOTTY_VERSION ?= $(shell sed -n 's/^ARG GOTTY_VERSION=//p' Dockerfile)
TAG ?= $(shell git rev-parse HEAD)
PLATFORMS ?= linux/amd64,linux/arm64

.PHONY: help demo shell tmux doctor build run push inspect lint test validate smoke check

.DEFAULT_GOAL := help

help: ## Show this help
	@awk -F ':.*## ' '/^[a-zA-Z_-]+:.*## / {printf "  make %-10s %s\n", $$1, $$2}' $(MAKEFILE_LIST)

demo: build ## Try the read-only monitor on localhost (no password)
shell: build ## Open an authenticated Bash shell
tmux: build ## Keep one authenticated session across browser tabs
doctor: ## Check local prerequisites without starting a terminal

demo shell tmux doctor:
	@bash scripts/launch.sh "$@" "$(LOCAL_IMAGE)"

run: shell

build: ## Build the image for this machine
	docker buildx build --load \
		--build-arg GOTTY_VERSION="$(GOTTY_VERSION)" \
		-t "$(LOCAL_IMAGE)" \
		.

push: ## Publish the optional multi-arch Docker Hub mirrors
	docker buildx build \
		--platform $(PLATFORMS) \
		--build-arg GOTTY_VERSION=$(GOTTY_VERSION) \
		-t $(IMAGE):latest \
		-t $(IMAGE):$(TAG) \
		-t $(LEGACY_IMAGE):latest \
		-t $(LEGACY_IMAGE):$(TAG) \
		--push \
		.

inspect: ## Inspect the Docker Hub mirror
	docker buildx imagetools inspect $(IMAGE):latest

lint: ## Lint the Dockerfile (hadolint) and shell scripts (shellcheck)
	docker run --rm -i -v "$(CURDIR)/.hadolint.yaml:/.hadolint.yaml:ro" \
		hadolint/hadolint hadolint --config /.hadolint.yaml - < Dockerfile
	docker run --rm -v "$(CURDIR):/mnt:ro" -w /mnt koalaman/shellcheck:stable \
		run_gotty.sh examples/*.sh scripts/*.sh tests/*.sh

test: ## Run shell regression tests
	@set -e; for f in tests/test_*.sh; do bash "$$f"; done

validate: ## Validate every Compose file
	@status=0; \
	for f in docker-compose.yml docker-compose.agent-cockpit.yml examples/*.compose.yml; do \
		if GOTTY_PASSWORD=dummy docker compose -f "$$f" config -q; then \
			echo "OK: $$f"; \
		else \
			echo "FAIL: $$f"; status=1; \
		fi; \
	done; \
	for profile in tailscale cloudflare; do \
		if GOTTY_PASSWORD=dummy docker compose -f docker-compose.agent-cockpit.yml --profile "$$profile" config -q; then \
			echo "OK: docker-compose.agent-cockpit.yml (profile=$$profile)"; \
		else \
			echo "FAIL: docker-compose.agent-cockpit.yml (profile=$$profile)"; status=1; \
		fi; \
	done; \
	exit "$$status"

smoke: build ## Exercise the running image with HTTP and HTTPS
	bash tests/smoke.sh "$(LOCAL_IMAGE)"

check: lint test validate smoke ## Run all local checks
