variable "region" {
  type = string
}

variable "cluster_name" {
  type = string
}

variable "cluster_endpoint" {
  type = string
}

variable "cluster_ca_data" {
  type = string
}

variable "oidc_provider_arn" {
  type = string
}

variable "oidc_provider_url" {
  type = string
}

variable "namespace" {
  type    = string
  default = "kube-system"
}

variable "karpenter_version" {
  type = string
}

variable "capacity_types" {
  description = "spot e/ou on-demand. Spot é bem mais barato para o lab."
  type        = list(string)
  default     = ["spot", "on-demand"]
}

variable "architectures" {
  description = "amd64 e arm64 (Graviton). Workloads que pedem arm64 só sobem se estiver aqui."
  type        = list(string)
  default     = ["amd64", "arm64"]
}

variable "general_cpu_limit" {
  description = "Teto de vCPU somando todos os nodes do NodePool general"
  type        = number
  default     = 16
}

variable "heavy_cpu_limit" {
  type    = number
  default = 16
}

variable "tags" {
  type    = map(string)
  default = {}
}
