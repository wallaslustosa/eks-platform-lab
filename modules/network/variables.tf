variable "name" {
  type = string
}

variable "cluster_name" {
  description = "Usado na tag karpenter.sh/discovery das subnets privadas"
  type        = string
}

variable "vpc_cidr" {
  type    = string
  default = "10.0.0.0/16"
}

variable "az_count" {
  type    = number
  default = 3
}

variable "tags" {
  type    = map(string)
  default = {}
}
