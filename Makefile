.PHONY: help local-up local-down bootstrap plan apply destroy kubeconfig fmt validate

LIVE := live/lab

help: ## Lista os comandos
	@grep -E '^[a-zA-Z_-]+:.*?## ' $(MAKEFILE_LIST) | awk 'BEGIN {FS = ":.*?## "}; {printf "  %-12s %s\n", $$1, $$2}'

local-up: ## Sobe a plataforma no kind (custo zero)
	./local/up.sh

local-down: ## Apaga o cluster kind
	./local/down.sh

bootstrap: ## Cria bucket de state, budget e role OIDC (uma vez só)
	cd bootstrap && terraform init && terraform apply

plan: ## Plan de todas as unidades
	cd $(LIVE) && terragrunt run --all plan

apply: ## Cria/atualiza o lab na AWS
	cd $(LIVE) && terragrunt run --all apply

destroy: ## Destrói o lab na ordem certa (SEMPRE ao fim da sessão)
	./scripts/destroy.sh

kubeconfig: ## Configura o kubectl para o cluster
	aws eks update-kubeconfig --name eks-lab --region us-east-1

fmt: ## Formata Terraform e HCL do Terragrunt
	terraform fmt -recursive
	terragrunt hcl fmt

validate: ## Valida todos os módulos sem tocar na AWS
	@for d in bootstrap modules/*/; do echo ">> $$d"; terraform -chdir=$$d init -backend=false -input=false >/dev/null && terraform -chdir=$$d validate; done
