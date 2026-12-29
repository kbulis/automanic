locals {
  stage = terraform.workspace
}

resource "terraform_data" "stage" {
  lifecycle {
    precondition {
      condition     = terraform.workspace != "default"
      error_message = "Select a stage workspace; default shares its state key across layers."
    }
  }
}

resource "terraform_data" "preconditions" {
  lifecycle {
  }
}

data "terraform_remote_state" "shared" {
  backend   = "s3"
  workspace = local.stage
  config = {
    bucket               = "${var.company}-infrastructure-state"
    workspace_key_prefix = "${var.project}/${var.region}/shared"
    key                  = "terraform.tfstate"
    region               = var.state_bucket_region
  }
}

provider "aws" {
  region              = var.region
  allowed_account_ids = [var.account_id]
  default_tags {
    tags = merge(data.terraform_remote_state.shared.outputs.default_tags, {
      "Application" = var.application
    })
  }
}

data "aws_default_tags" "application" {
}

data "aws_caller_identity" "me" {
}

resource "random_string" "random" {
  length  = 5
  special = false
  upper   = false
}
