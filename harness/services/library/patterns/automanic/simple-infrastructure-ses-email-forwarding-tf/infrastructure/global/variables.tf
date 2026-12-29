variable "region" {
  type    = string
  default = "$region"
}

variable "email_domain" {
  type = string
  validation {
    condition     = can(regex("^[a-z0-9]([a-z0-9-]*[a-z0-9])?(\\.[a-z0-9]([a-z0-9-]*[a-z0-9])?)+$", var.email_domain))
    error_message = "email_domain must be a lowercase domain name without a trailing dot, like example.com."
  }
  default = "$email_domain"
}

variable "recipients" {
  type = string
  validation {
    condition     = alltrue([for address in split(",", var.recipients) : can(regex("^[^@\\s]+@[^@\\s]+\\.[^@\\s]+$", trimspace(address)))])
    error_message = "recipients must be email addresses separated by commas, like one@example.com,two@example.org."
  }
  default = "$recipients"
}
