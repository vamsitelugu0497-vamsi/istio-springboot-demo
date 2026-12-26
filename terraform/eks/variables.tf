variable "admin_cidr" {
  type        = string
  description = "Your current public IPv4 address with a /32 suffix. The public EKS API allows only that address."

  validation {
    condition     = can(cidrnetmask(var.admin_cidr)) && can(regex("^[0-9.]+/32$", var.admin_cidr)) && var.admin_cidr != "0.0.0.0/32"
    error_message = "Provide a single public IPv4 address in CIDR format, for example 203.0.113.10/32 (illustrative address)."
  }
}

locals {
  region             = "us-east-1"
  cluster_name       = "istio-springboot-demo"
  kubernetes_version = "1.36"
  vpc_cidr           = "10.40.0.0/16"
}
