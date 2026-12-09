# -----------------------------------------------------------------------------
# Configuração comum a todas as unidades: backend S3, provider AWS e tags.
# Cada unidade em live/<ambiente>/<componente> inclui este arquivo.
# -----------------------------------------------------------------------------

locals {
  env        = read_terragrunt_config(find_in_parent_folders("env.hcl")).locals
  project    = "eks-lab"
  region     = local.env.region
  account_id = local.env.account_id

  default_tags = {
    Project     = local.project
    Environment = local.env.environment
    ManagedBy   = "terragrunt"
  }
}

remote_state {
  backend = "s3"

  generate = {
    path      = "backend.tf"
    if_exists = "overwrite_terragrunt"
  }
  config = {
    bucket       = "${local.project}-tfstate-${local.account_id}"
    key          = "${path_relative_to_include()}/terraform.tfstate"
    region       = local.region
    encrypt      = true
    use_lockfile = true # lock nativo do S3 (Terraform >= 1.10), sem DynamoDB
  }
}

generate "provider_aws" {
  path      = "provider_aws.tf"
  if_exists = "overwrite_terragrunt"

  contents = <<-EOF
    provider "aws" {
      region              = "${local.region}"
      allowed_account_ids = ["${local.account_id}"]
      default_tags {
        tags = ${jsonencode(local.default_tags)}
      }
    }
  EOF
}

inputs = {
  region = local.region
  tags   = local.default_tags
}
