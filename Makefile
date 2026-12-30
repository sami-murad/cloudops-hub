# Shortcuts for Linux, macOS and CI. On Windows, use the PowerShell scripts in scripts/.
.DEFAULT_GOAL := help
.PHONY: help up monitoring stop logs status test-backend test-frontend

help: ## Show this list
	@grep -E '^[a-z-]+:.*##' $(MAKEFILE_LIST) | sed -E 's/:.*## /: /'

up: ## Build and start the complete application
	docker compose up --build --detach --wait

monitoring: ## The same, with Prometheus and Grafana
	docker compose --profile monitoring up --build --detach --wait

stop: ## Stop the application and keep its data
	docker compose --profile monitoring stop

logs: ## Follow the logs
	docker compose logs --follow

status: ## Show the containers
	docker compose ps

test-backend: ## Run the backend checks (needs backend/.venv and the database)
	cd backend && .venv/bin/python -m ruff check . && .venv/bin/python -m ruff format --check . \
	  && .venv/bin/python -m pytest --cov

test-frontend: ## Run the frontend checks (needs npm ci)
	cd frontend && npm run lint && npm run format:check && npm run typecheck && npm test
