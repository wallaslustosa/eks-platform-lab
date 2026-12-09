#!/usr/bin/env bash
# -----------------------------------------------------------------------------
# Destrói o lab NA ORDEM CERTA.
# Ingress (ALB) e nodes do Karpenter são criados pelo Kubernetes, não pelo
# Terraform. Se não forem removidos antes, o destroy da VPC trava porque ainda
# há ENIs, load balancers e instâncias usando as subnets.
# -----------------------------------------------------------------------------
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
ENV_FILE="$ROOT/live/lab/env.hcl"
CLUSTER="$(grep -E '^\s+cluster_name\s*=' "$ENV_FILE" | sed -E 's/.*"(.*)".*/\1/')"
REGION="$(grep -E '^\s+region\s*=' "$ENV_FILE" | sed -E 's/.*"(.*)".*/\1/')"

if aws eks describe-cluster --name "$CLUSTER" --region "$REGION" >/dev/null 2>&1; then
  aws eks update-kubeconfig --name "$CLUSTER" --region "$REGION"

  echo ">> 1/4 Removendo apps do Argo CD (senão ele recria tudo)"
  kubectl delete applications.argoproj.io --all -n argocd --ignore-not-found --wait=true || true

  echo ">> 2/4 Removendo Ingress e Services LoadBalancer (ALB/NLB)"
  kubectl delete ingress --all -A --ignore-not-found --wait=true || true
  kubectl get svc -A -o json \
    | jq -r '.items[] | select(.spec.type=="LoadBalancer") | "\(.metadata.namespace) \(.metadata.name)"' \
    | while read -r ns name; do kubectl delete svc "$name" -n "$ns" --wait=true; done

  echo ">> 3/4 Removendo NodePools (o Karpenter termina as instâncias)"
  kubectl delete nodepools.karpenter.sh --all --ignore-not-found --wait=true || true
  kubectl wait --for=delete nodeclaims.karpenter.sh --all --timeout=5m || true
fi

echo ">> 4/4 terragrunt destroy em todas as unidades (ordem reversa)"
cd "$ROOT/live/lab"
terragrunt run --all --non-interactive destroy
