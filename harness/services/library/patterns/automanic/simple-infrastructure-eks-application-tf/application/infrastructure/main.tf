locals {
  stage = terraform.workspace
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

resource "aws_ssm_parameter" "variables" {
  name  = "/${var.project}/${var.application}/${local.stage}/variables"
  type  = "SecureString"
  value = <<-EOT
    STAGE=${local.stage}
  EOT
  lifecycle {
    ignore_changes = [
      value
    ]
  }
}
