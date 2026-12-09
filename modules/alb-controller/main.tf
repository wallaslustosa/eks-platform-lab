# -----------------------------------------------------------------------------
# AWS Load Balancer Controller: transforma Ingress em ALB e Service em NLB.
# iam_policy.json é a policy oficial do projeto (kubernetes-sigs).
# -----------------------------------------------------------------------------

resource "aws_iam_policy" "this" {
  name   = "AWSLoadBalancerController-${var.cluster_name}"
  policy = file("${path.module}/iam_policy.json")
  tags   = var.tags
}

module "irsa" {
  source = "../irsa"

  role_name         = "${var.cluster_name}-alb-controller"
  oidc_provider_arn = var.oidc_provider_arn
  oidc_provider_url = var.oidc_provider_url
  namespace         = "kube-system"
  service_account   = "aws-load-balancer-controller"
  policy_arns       = { alb = aws_iam_policy.this.arn }
  tags              = var.tags
}

resource "helm_release" "this" {
  name       = "aws-load-balancer-controller"
  namespace  = "kube-system"
  repository = "https://aws.github.io/eks-charts"
  chart      = "aws-load-balancer-controller"
  version    = var.chart_version

  values = [yamlencode({
    clusterName  = var.cluster_name
    region       = var.region
    vpcId        = var.vpc_id # passado explícito: com IMDS hop limit 1 o pod não descobre sozinho
    replicaCount = 2

    serviceAccount = {
      name        = "aws-load-balancer-controller"
      annotations = { "eks.amazonaws.com/role-arn" = module.irsa.role_arn }
    }
    nodeSelector = { "node-role" = "system" }
  })]
}
