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

variable "enable_istio" {
  type    = bool
  default = true
}

variable "enable_argocd" {
  type    = bool
  default = true
}

variable "enable_monitoring" {
  type    = bool
  default = true
}

variable "istio_version" {
  type = string
}

variable "argocd_chart_version" {
  type = string
}

variable "monitoring_chart_version" {
  type = string
}

variable "istiod_values" {
  type    = string
  default = ""
}

variable "argocd_values" {
  type    = string
  default = ""
}

variable "monitoring_values" {
  type    = string
  default = ""
}
