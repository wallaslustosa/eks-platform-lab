include "root" {
  path = find_in_parent_folders("root.hcl")
}

terraform {
  # O // copia a pasta modules inteira, então o eks enxerga ../irsa
  source = "${get_repo_root()}/modules//eks"
}

locals {
  env = read_terragrunt_config(find_in_parent_folders("env.hcl")).locals
}

dependency "network" {
  config_path = "../network"

  mock_outputs = {
    vpc_id             = "vpc-00000000"
    private_subnet_ids = ["subnet-aaaa", "subnet-bbbb", "subnet-cccc"]
  }
  mock_outputs_allowed_terraform_commands = ["init", "validate", "plan"]
}

inputs = {
  cluster_name         = local.env.cluster_name
  cluster_version      = local.env.versions.kubernetes
  subnet_ids           = dependency.network.outputs.private_subnet_ids
  admin_principal_arns = local.env.admin_principal_arns
  public_access_cidrs  = local.env.public_access_cidrs
}
