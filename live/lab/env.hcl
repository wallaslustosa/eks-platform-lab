# -----------------------------------------------------------------------------
# Tudo que muda por ambiente fica aqui. Para criar um "dev2", copie a pasta
# live/lab inteira e troque só este arquivo: essa é a padronização.
# -----------------------------------------------------------------------------

locals {
  environment  = "lab"
  region       = "us-east-1"
  account_id   = get_aws_account_id() # lido das credenciais ativas: nada fixo no repo
  cluster_name = "eks-lab"

  # Quem vira admin do cluster: seu usuário/role e a role do GitHub Actions
  admin_principal_arns = [
    "arn:aws:iam::${local.account_id}:user/nood-lab", # seu usuário IAM
    "arn:aws:iam::${local.account_id}:role/eks-lab-github-actions",
  ]

  # Restrinja o endpoint da API ao seu IP: curl ifconfig.me
  public_access_cidrs = ["0.0.0.0/0"]

  # Versões centralizadas: atualizar o cluster = mudar aqui e abrir PR
  versions = {
    kubernetes      = "1.35"
    karpenter       = "1.14.1"
    alb_controller  = "3.7.1"
    istio           = "1.30.9"
    argocd_chart    = "10.20.4"
    kube_prometheus = "94.5.0"
  }
}
