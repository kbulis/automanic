resource "terraform_data" "global" {
  lifecycle {
    precondition {
      condition     = terraform.workspace == "common"
      error_message = "Select the common workspace; this layer keeps one state for every stage."
    }
  }
}

provider "aws" {
  region              = var.region
  allowed_account_ids = [var.account_id]
  default_tags {
    tags = {
      "Company"     = var.company
      "Project"     = var.project
      "Application" = "shared"
      "Environment" = terraform.workspace
      "Terraformed" = true
    }
  }
}
