include "root" {
  path = find_in_parent_folders("root.hcl")
}

terraform {
  source = "${get_repo_root()}/modules//platform"
}

locals {
  env = read_terragrunt_config(find_in_parent_folders("env.hcl")).locals
}

dependency "eks" {
  config_path = "../eks"

  mock_outputs = {
    cluster_name     = "eks-lab"
    cluster_endpoint = "https://mock.eks.amazonaws.com"
    cluster_ca_data  = "bW9jaw=="
  }
  mock_outputs_allowed_terraform_commands = ["init", "validate", "plan"]
}

# Só ordem: a plataforma sobe depois que Karpenter e ALB Controller existem
dependencies {
  paths = ["../karpenter", "../alb-controller"]
}

inputs = {
  cluster_name     = dependency.eks.outputs.cluster_name
  cluster_endpoint = dependency.eks.outputs.cluster_endpoint
  cluster_ca_data  = dependency.eks.outputs.cluster_ca_data

  istio_version            = local.env.versions.istio
  argocd_chart_version     = local.env.versions.argocd_chart
  monitoring_chart_version = local.env.versions.kube_prometheus

  # Mesmos values do cluster local
  istiod_values     = file("${get_repo_root()}/values/istiod.yaml")
  argocd_values     = file("${get_repo_root()}/values/argocd.yaml")
  monitoring_values = file("${get_repo_root()}/values/kube-prometheus-stack.yaml")
}
