variable "role_name" {
  type = string
}

variable "oidc_provider_arn" {
  type = string
}

variable "oidc_provider_url" {
  description = "URL do issuer OIDC sem o https://"
  type        = string
}

variable "namespace" {
  type = string
}

variable "service_account" {
  type = string
}

variable "policy_arns" {
  description = "Mapa nome => ARN de policies gerenciadas"
  type        = map(string)
  default     = {}
}

variable "inline_policies" {
  description = "Mapa nome => JSON de policies inline"
  type        = map(string)
  default     = {}
}

variable "tags" {
  type    = map(string)
  default = {}
}
