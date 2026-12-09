variable "project" {
  description = "Prefixo dos recursos. Precisa bater com o 'project' do live/root.hcl."
  type        = string
  default     = "eks-lab"
}

variable "region" {
  type    = string
  default = "us-east-1"
}

variable "github_repo" {
  description = "Repositório no formato usuario/repo, ex: carlos-lyra/eks-platform-lab"
  type        = string
}

variable "budget_email" {
  description = "E-mail que recebe os alertas de custo"
  type        = string
}

variable "monthly_budget_usd" {
  description = "Limite mensal em dólares para o alerta"
  type        = string
  default     = "30"
}

variable "github_owner_id" {
  description = "ID numérico do dono do repo (formato imutável do sub). Ex: 12345678"
  type        = string
  default     = ""
}

variable "github_repo_id" {
  description = "ID numérico do repositório (formato imutável do sub). Ex: 987654321"
  type        = string
  default     = ""
}
