variable "company" {
  type = string
  validation {
    condition     = can(regex("^[a-z]+$", var.company))
    error_message = "company must be lowercase letters."
  }
  default = "$company"
}

variable "project" {
  type = string
  validation {
    condition     = can(regex("^[a-z]+$", var.project))
    error_message = "project must be lowercase letters."
  }
  default = "$project"
}

variable "region" {
  type = string
  validation {
    condition     = can(regex("^[a-z]{2}(-[a-z]+)+-[0-9]+$", var.region))
    error_message = "region must be an aws region name, like us-west-2."
  }
  default = "$region"
}

variable "state_bucket_region" {
  type = string
  validation {
    condition     = can(regex("^[a-z]{2}(-[a-z]+)+-[0-9]+$", var.state_bucket_region))
    error_message = "state_bucket_region must be an aws region name, like us-west-2."
  }
  default = "$state_bucket_region"
}

variable "account_id" {
  type = string
  validation {
    condition     = can(regex("^[0-9]{12}$", var.account_id))
    error_message = "account_id must be a 12-digit aws account id."
  }
  default = "$account_id"
}
