TOFU ?= tofu
SHELL := /bin/bash

.PHONY: check infra-check local-test

check:
	docker compose --env-file .env.example config --quiet
	PUBLIC_WEB_DOMAIN=cameras.example.org ACME_EMAIL=ops@example.org \
		docker compose --env-file .env.example -f docker-compose.yml -f docker-compose.public-web.yml config --quiet
	for script in scripts/*.sh; do bash -n "$$script" || exit; done

infra-check:
	$(TOFU) -chdir=terraform fmt -check -recursive
	$(TOFU) -chdir=terraform init -backend=false -input=false
	$(TOFU) -chdir=terraform validate
	$(TOFU) -chdir=terraform test

local-test:
	python3 tests/integration.py
