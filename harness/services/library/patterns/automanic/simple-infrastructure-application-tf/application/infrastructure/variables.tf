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

variable "application" {
  type = string
  validation {
    condition     = can(regex("^[a-z]+$", var.application))
    error_message = "application must be lowercase letters."
  }
  validation {
    condition     = var.application != "shared"
    error_message = "application can't be shared; the base layer keeps its state under that name."
  }
  validation {
    condition     = var.application != "global"
    error_message = "application can't be global; the base reserves common state under that name."
  }
  validation {
    condition     = var.application != "common"
    error_message = "application can't be common; the eks application facet keeps the common application under that name."
  }
  validation {
    condition     = var.application != "deploy"
    error_message = "application can't be deploy; the base layer keeps the deploy image's directory and repository under that name."
  }
  validation {
    condition     = var.application != "services"
    error_message = "application can't be services; the eks application facet keeps its umbrella chart under that name."
  }
  default = "$application"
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
