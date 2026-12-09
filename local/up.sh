#!/usr/bin/env bash
# Sobe a mesma plataforma do EKS num cluster kind, usando os mesmos values.
# Requisitos: docker, kind, kubectl, helm
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
ENV_FILE="$ROOT/live/lab/env.hcl"

# Lê as versões do env.hcl para local e AWS ficarem iguais
v() { grep -E "^\s+$1\s*=" "$ENV_FILE" | head -1 | sed -E 's/.*"(.*)".*/\1/'; }
ISTIO_VERSION="$(v istio)"
ARGOCD_VERSION="$(v argocd_chart)"
PROM_VERSION="$(v kube_prometheus)"

if ! kind get clusters | grep -q '^eks-lab-local$'; then
  kind create cluster --config "$ROOT/local/kind-config.yaml"
fi

helm repo add istio https://istio-release.storage.googleapis.com/charts >/dev/null
helm repo add argo https://argoproj.github.io/argo-helm >/dev/null
helm repo add prometheus-community https://prometheus-community.github.io/helm-charts >/dev/null
helm repo update >/dev/null

echo ">> Istio $ISTIO_VERSION"
helm upgrade --install istio-base istio/base -n istio-system --create-namespace --version "$ISTIO_VERSION" --wait
helm upgrade --install istiod istio/istiod -n istio-system --version "$ISTIO_VERSION" -f "$ROOT/values/istiod.yaml" --wait

echo ">> Argo CD $ARGOCD_VERSION"
helm upgrade --install argocd argo/argo-cd -n argocd --create-namespace --version "$ARGOCD_VERSION" -f "$ROOT/values/argocd.yaml" --wait

if [[ "${SKIP_MONITORING:-false}" != "true" ]]; then
  echo ">> kube-prometheus-stack $PROM_VERSION"
  helm upgrade --install kube-prometheus-stack prometheus-community/kube-prometheus-stack -n monitoring --create-namespace \
    --version "$PROM_VERSION" -f "$ROOT/values/kube-prometheus-stack.yaml" --wait --timeout 10m
fi

cat <<'EOF'

Pronto! Próximos passos:
  Senha do Argo CD:  kubectl -n argocd get secret argocd-initial-admin-secret -o jsonpath='{.data.password}' | base64 -d
  UI do Argo CD:     kubectl -n argocd port-forward svc/argocd-server 8080:80   -> http://localhost:8080
  Grafana:           kubectl -n monitoring port-forward svc/kube-prometheus-stack-grafana 3000:80
EOF
