# -----------------------------------------------------------------------------
# Bootstrap: roda UMA vez, com state local, antes de tudo.
# Cria o bucket de state, o alerta de custo e a role OIDC do GitHub Actions.
# -----------------------------------------------------------------------------

terraform {
  required_version = ">= 1.10"
  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 6.0"
    }
  }
}

provider "aws" {
  region = var.region
  default_tags {
    tags = {
      Project   = var.project
      ManagedBy = "terraform-bootstrap"
    }
  }
}

data "aws_caller_identity" "current" {}

locals {
  account_id   = data.aws_caller_identity.current.account_id
  state_bucket = "${var.project}-tfstate-${local.account_id}"

  # O GitHub pode mandar o "sub" em dois formatos:
  #   antigo:  repo:dono/repo:...
  #   imutável: repo:dono@ID_DONO/repo@ID_REPO:...  (resiste a renomear conta/repo)
  # Aceitamos os dois. Os IDs aparecem no CloudTrail, no campo userName.
  github_owner = split("/", var.github_repo)[0]
  github_name  = split("/", var.github_repo)[1]

  github_prefixes = concat(
    ["repo:${var.github_repo}"],
    var.github_owner_id != "" && var.github_repo_id != "" ? [
      "repo:${local.github_owner}@${var.github_owner_id}/${local.github_name}@${var.github_repo_id}"
    ] : []
  )

  github_subjects = flatten([
    for p in local.github_prefixes : [
      "${p}:ref:refs/heads/main",
      "${p}:pull_request",
      "${p}:environment:lab",
    ]
  ])
}

# --- Bucket de state (com lock nativo do S3, sem DynamoDB) -------------------

resource "aws_s3_bucket" "state" {
  bucket = local.state_bucket
}

resource "aws_s3_bucket_versioning" "state" {
  bucket = aws_s3_bucket.state.id
  versioning_configuration {
    status = "Enabled"
  }
}

resource "aws_s3_bucket_server_side_encryption_configuration" "state" {
  bucket = aws_s3_bucket.state.id
  rule {
    apply_server_side_encryption_by_default {
      sse_algorithm = "AES256"
    }
  }
}

resource "aws_s3_bucket_public_access_block" "state" {
  bucket                  = aws_s3_bucket.state.id
  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

# --- Alerta de custo: o mais importante de um lab na AWS ---------------------

resource "aws_budgets_budget" "lab" {
  name         = "${var.project}-mensal"
  budget_type  = "COST"
  limit_amount = var.monthly_budget_usd
  limit_unit   = "USD"
  time_unit    = "MONTHLY"

  notification {
    comparison_operator        = "GREATER_THAN"
    threshold                  = 50
    threshold_type             = "PERCENTAGE"
    notification_type          = "ACTUAL"
    subscriber_email_addresses = [var.budget_email]
  }

  notification {
    comparison_operator        = "GREATER_THAN"
    threshold                  = 100
    threshold_type             = "PERCENTAGE"
    notification_type          = "FORECASTED"
    subscriber_email_addresses = [var.budget_email]
  }
}

# --- GitHub Actions via OIDC (sem access key guardada no GitHub) ------------

resource "aws_iam_openid_connect_provider" "github" {
  url            = "https://token.actions.githubusercontent.com"
  client_id_list = ["sts.amazonaws.com"]
}

data "aws_iam_policy_document" "github_assume" {
  statement {
    # TagSession: a action do GitHub envia tags de sessão (repo, branch, actor...)
    actions = ["sts:AssumeRoleWithWebIdentity", "sts:TagSession"]

    principals {
      type        = "Federated"
      identifiers = [aws_iam_openid_connect_provider.github.arn]
    }

    condition {
      test     = "StringEquals"
      variable = "token.actions.githubusercontent.com:aud"
      values   = ["sts.amazonaws.com"]
    }

    # Só este repositório pode assumir a role: branch main, PRs e jobs que
    # usam o environment "lab" (com environment, o "sub" do token muda).
    condition {
      test     = "StringLike"
      variable = "token.actions.githubusercontent.com:sub"
      values   = local.github_subjects
    }
  }
}

resource "aws_iam_role" "github_actions" {
  name               = "${var.project}-github-actions"
  assume_role_policy = data.aws_iam_policy_document.github_assume.json
}

# Lab: AdministratorAccess para simplificar.
# Em produção, troque por uma policy com só o que a pipeline precisa
# (bom exercício de least privilege — ver roteiro, fase 6).
resource "aws_iam_role_policy_attachment" "github_admin" {
  role       = aws_iam_role.github_actions.name
  policy_arn = "arn:aws:iam::aws:policy/AdministratorAccess"
}
