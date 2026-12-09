# -----------------------------------------------------------------------------
# Karpenter: IAM (node role + controller via IRSA), fila de interrupção
# (SQS + EventBridge), Helm do controller e os NodePools.
# Policies baseadas no CloudFormation oficial do Karpenter.
# -----------------------------------------------------------------------------

data "aws_partition" "current" {}
data "aws_region" "current" {}
data "aws_caller_identity" "current" {}

locals {
  partition  = data.aws_partition.current.partition
  region     = data.aws_region.current.region
  account_id = data.aws_caller_identity.current.account_id
  cluster    = var.cluster_name
}

# --- Role dos nodes criados pelo Karpenter -----------------------------------

data "aws_iam_policy_document" "node_assume" {
  statement {
    actions = ["sts:AssumeRole"]
    principals {
      type        = "Service"
      identifiers = ["ec2.amazonaws.com"]
    }
  }
}

resource "aws_iam_role" "node" {
  name               = "KarpenterNodeRole-${local.cluster}"
  assume_role_policy = data.aws_iam_policy_document.node_assume.json
  tags               = var.tags
}

# Sem AmazonEKS_CNI_Policy: a VPC CNI já usa IRSA (ver módulo eks)
resource "aws_iam_role_policy_attachment" "node" {
  for_each = {
    worker = "arn:${local.partition}:iam::aws:policy/AmazonEKSWorkerNodePolicy"
    ecr    = "arn:${local.partition}:iam::aws:policy/AmazonEC2ContainerRegistryPullOnly"
    ssm    = "arn:${local.partition}:iam::aws:policy/AmazonSSMManagedInstanceCore"
  }
  role       = aws_iam_role.node.name
  policy_arn = each.value
}

# Libera os nodes do Karpenter para entrar no cluster
resource "aws_eks_access_entry" "node" {
  cluster_name  = local.cluster
  principal_arn = aws_iam_role.node.arn
  type          = "EC2_LINUX"
  tags          = var.tags
}

# --- Fila de interrupção (spot, manutenção, rebalance) ----------------------

resource "aws_sqs_queue" "interruption" {
  name                      = local.cluster
  message_retention_seconds = 300
  sqs_managed_sse_enabled   = true
  tags                      = var.tags
}

data "aws_iam_policy_document" "queue" {
  statement {
    sid       = "EventBridgeWrite"
    actions   = ["sqs:SendMessage"]
    resources = [aws_sqs_queue.interruption.arn]
    principals {
      type        = "Service"
      identifiers = ["events.amazonaws.com", "sqs.amazonaws.com"]
    }
  }

  statement {
    sid       = "DenyHTTP"
    effect    = "Deny"
    actions   = ["sqs:*"]
    resources = [aws_sqs_queue.interruption.arn]
    principals {
      type        = "*"
      identifiers = ["*"]
    }
    condition {
      test     = "Bool"
      variable = "aws:SecureTransport"
      values   = ["false"]
    }
  }
}

resource "aws_sqs_queue_policy" "interruption" {
  queue_url = aws_sqs_queue.interruption.url
  policy    = data.aws_iam_policy_document.queue.json
}

locals {
  interruption_events = {
    health    = { source = ["aws.health"], detail-type = ["AWS Health Event"] }
    spot      = { source = ["aws.ec2"], detail-type = ["EC2 Spot Instance Interruption Warning"] }
    rebalance = { source = ["aws.ec2"], detail-type = ["EC2 Instance Rebalance Recommendation"] }
    state     = { source = ["aws.ec2"], detail-type = ["EC2 Instance State-change Notification"] }
    capacity  = { source = ["aws.ec2"], detail-type = ["EC2 Capacity Reservation Instance Interruption Warning"] }
  }
}

resource "aws_cloudwatch_event_rule" "interruption" {
  for_each      = local.interruption_events
  name          = "${local.cluster}-karpenter-${each.key}"
  event_pattern = jsonencode(each.value)
  tags          = var.tags
}

resource "aws_cloudwatch_event_target" "interruption" {
  for_each = local.interruption_events
  rule     = aws_cloudwatch_event_rule.interruption[each.key].name
  arn      = aws_sqs_queue.interruption.arn
}

# --- Policies do controller --------------------------------------------------
# Os JSONs em policies/ seguem o CloudFormation oficial do Karpenter.
# Abrir e ler cada um é um ótimo exercício de IAM (Conditions com tags!).

locals {
  policy_vars = {
    partition     = local.partition
    region        = local.region
    account_id    = local.account_id
    cluster_name  = local.cluster
    node_role_arn = aws_iam_role.node.arn
    queue_arn     = aws_sqs_queue.interruption.arn
  }

  controller_policies = toset([
    "node-lifecycle",
    "iam-integration",
    "eks-integration",
    "interruption",
    "zonal-shift",
    "resource-discovery",
  ])
}

resource "aws_iam_policy" "controller" {
  for_each = local.controller_policies
  name     = "KarpenterController-${each.key}-${local.cluster}"
  policy   = templatefile("${path.module}/policies/${each.key}.json.tftpl", local.policy_vars)
  tags     = var.tags
}

module "irsa" {
  source = "../irsa"

  role_name         = "KarpenterController-${local.cluster}"
  oidc_provider_arn = var.oidc_provider_arn
  oidc_provider_url = var.oidc_provider_url
  namespace         = var.namespace
  service_account   = "karpenter"
  policy_arns       = { for k, p in aws_iam_policy.controller : k => p.arn }
  tags              = var.tags
}

# --- Helm: CRDs, controller e NodePools --------------------------------------

resource "helm_release" "crd" {
  name       = "karpenter-crd"
  namespace  = var.namespace
  repository = "oci://public.ecr.aws/karpenter"
  chart      = "karpenter-crd"
  version    = var.karpenter_version
}

resource "helm_release" "karpenter" {
  name       = "karpenter"
  namespace  = var.namespace
  repository = "oci://public.ecr.aws/karpenter"
  chart      = "karpenter"
  version    = var.karpenter_version
  skip_crds  = true # CRDs vêm do chart karpenter-crd acima

  values = [yamlencode({
    replicas = 1

    settings = {
      clusterName       = local.cluster
      clusterEndpoint   = var.cluster_endpoint
      interruptionQueue = aws_sqs_queue.interruption.name
    }
    serviceAccount = {
      name        = "karpenter"
      annotations = { "eks.amazonaws.com/role-arn" = module.irsa.role_arn }
    }
    # Karpenter roda no node group "system", nunca num node que ele mesmo gerencia
    nodeSelector = { "node-role" = "system" }

    controller = {
      resources = {
        requests = { cpu = "200m", memory = "512Mi" }
        limits   = { memory = "1Gi" }
      }
    }
  })]

  depends_on = [helm_release.crd, aws_eks_access_entry.node]
}

resource "helm_release" "nodepools" {
  name      = "karpenter-nodepools"
  namespace = var.namespace
  chart     = "${path.module}/charts/karpenter-nodepools"

  values = [yamlencode({
    clusterName   = local.cluster
    nodeRoleName  = aws_iam_role.node.name
    capacityTypes = var.capacity_types
    architectures = var.architectures
    general       = { cpuLimit = var.general_cpu_limit }
    heavy         = { cpuLimit = var.heavy_cpu_limit }
  })]

  depends_on = [helm_release.karpenter]
}
