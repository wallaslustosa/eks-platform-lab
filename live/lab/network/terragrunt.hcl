include "root" {
  path = find_in_parent_folders("root.hcl")
}

terraform {
  source = "${get_repo_root()}/modules//network"
}

locals {
  env = read_terragrunt_config(find_in_parent_folders("env.hcl")).locals
}

inputs = {
  name         = local.env.cluster_name
  cluster_name = local.env.cluster_name
  vpc_cidr     = "10.0.0.0/16"
  az_count     = 3
}
