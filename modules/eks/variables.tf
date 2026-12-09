variable "cluster_name" {
  type = string
}

variable "cluster_version" {
  description = "Versão do Kubernetes. Confira as versões em standard support: aws eks describe-cluster-versions"
  type        = string
}

variable "subnet_ids" {
  description = "Subnets privadas"
  type        = list(string)
}

variable "endpoint_public_access" {
  description = "Endpoint público da API. No lab fica true para o kubectl funcionar de casa."
  type        = bool
  default     = true
}

variable "public_access_cidrs" {
  description = "Quem pode chegar no endpoint público. Troque por SEU_IP/32."
  type        = list(string)
  default     = ["0.0.0.0/0"]
}

variable "admin_principal_arns" {
  description = "ARNs de usuários/roles IAM com acesso admin ao cluster"
  type        = list(string)
}

variable "cluster_log_types" {
  description = "Logs do control plane no CloudWatch (geram custo). Ex: [\"api\", \"audit\"]"
  type        = list(string)
  default     = []
}

variable "system_instance_types" {
  type    = list(string)
  default = ["t3.large"]
}

variable "system_min_size" {
  type    = number
  default = 2
}

variable "system_desired_size" {
  type    = number
  default = 2
}

variable "system_max_size" {
  type    = number
  default = 3
}

variable "tags" {
  type    = map(string)
  default = {}
}
