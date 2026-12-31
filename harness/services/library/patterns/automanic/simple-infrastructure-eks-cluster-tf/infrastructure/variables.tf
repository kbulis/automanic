variable "project" {
  type    = string
  default = "$project"
}

variable "cluster_public_access_cidrs" {
  type = string
  validation {
    condition     = alltrue([for cidr in split(",", var.cluster_public_access_cidrs) : can(cidrnetmask(trimspace(cidr)))])
    error_message = "cluster_public_access_cidrs must be ipv4 cidr blocks separated by commas, like 0.0.0.0/0 or 203.0.113.0/24,198.51.100.7/32."
  }
  default = "$cluster_public_access_cidrs"
}

variable "cicd_user" {
  type = string
  validation {
    condition     = can(regex("^[A-Za-z0-9+=,.@_-]{0,64}$", var.cicd_user))
    error_message = "cicd_user must be an iam user's name, without its path or arn, or empty for none."
  }
  default = "$cicd_user"
}

variable "ingress_domain" {
  type = string
  validation {
    condition     = can(regex("^[a-z0-9]([a-z0-9-]*[a-z0-9])?(\\.[a-z0-9]([a-z0-9-]*[a-z0-9])?)+$", var.ingress_domain))
    error_message = "ingress_domain must be a lowercase domain name without a trailing dot, like example.com."
  }
  default = "$ingress_domain"
}
