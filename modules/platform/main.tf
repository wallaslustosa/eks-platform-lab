# -----------------------------------------------------------------------------
# Plataforma: Istio (service mesh), Argo CD (GitOps) e kube-prometheus-stack
# (Prometheus + Grafana). Os values ficam em /values e são os MESMOS usados
# no cluster local (kind), então o que você testa em casa é o que sobe na AWS.
# -----------------------------------------------------------------------------

# --- Istio -------------------------------------------------------------------

resource "helm_release" "istio_base" {
  count = var.enable_istio ? 1 : 0

  name             = "istio-base"
  namespace        = "istio-system"
  create_namespace = true
  repository       = "https://istio-release.storage.googleapis.com/charts"
  chart            = "base"
  version          = var.istio_version
}

resource "helm_release" "istiod" {
  count = var.enable_istio ? 1 : 0

  name       = "istiod"
  namespace  = "istio-system"
  repository = "https://istio-release.storage.googleapis.com/charts"
  chart      = "istiod"
  version    = var.istio_version
  values     = [var.istiod_values]

  depends_on = [helm_release.istio_base]
}

# --- Argo CD -----------------------------------------------------------------

resource "helm_release" "argocd" {
  count = var.enable_argocd ? 1 : 0

  name             = "argocd"
  namespace        = "argocd"
  create_namespace = true
  repository       = "https://argoproj.github.io/argo-helm"
  chart            = "argo-cd"
  version          = var.argocd_chart_version
  values           = [var.argocd_values]
}

# --- Monitoramento -----------------------------------------------------------

resource "helm_release" "monitoring" {
  count = var.enable_monitoring ? 1 : 0

  name             = "kube-prometheus-stack"
  namespace        = "monitoring"
  create_namespace = true
  repository       = "https://prometheus-community.github.io/helm-charts"
  chart            = "kube-prometheus-stack"
  version          = var.monitoring_chart_version
  values           = [var.monitoring_values]
  timeout          = 600
}
