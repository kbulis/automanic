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

resource "terraform_data" "preconditions" {
  lifecycle {
    precondition {
      condition     = length("${var.project}-${var.application}-${local.stage}-$volume-") + random_string.random.length <= 64
      error_message = "Shorten project, application, stage or volume; the $volume volume's creation token can't exceed 64 characters."
    }
  }
}

resource "aws_efs_file_system" "$volume" {
  creation_token = "${var.project}-${var.application}-${local.stage}-$volume-${random_string.random.result}"
  encrypted      = true
  tags = {
    Name = "${var.project}-${var.application}-${local.stage}-$volume-${random_string.random.result}"
  }
}

resource "aws_efs_backup_policy" "$volume" {
  file_system_id = aws_efs_file_system.$volume.id
  backup_policy {
    status = "ENABLED"
  }
}

locals {
  access_point_arns = [
    aws_efs_access_point.$volume.arn
  ]
}

resource "aws_efs_file_system_policy" "$volume" {
  file_system_id = aws_efs_file_system.$volume.id
  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Effect = "Allow"
        Principal = {
          AWS = "*"
        }
        Action = [
          "elasticfilesystem:ClientMount",
          "elasticfilesystem:ClientWrite"
        ]
        Resource = aws_efs_file_system.$volume.arn
        Condition = {
          Bool = {
            "elasticfilesystem:AccessedViaMountTarget" = "true"
          }
          StringEquals = {
            "elasticfilesystem:AccessPointArn" = local.access_point_arns
          }
        }
      },
      {
        Effect = "Deny"
        Principal = {
          AWS = "*"
        }
        Action   = "*"
        Resource = aws_efs_file_system.$volume.arn
        Condition = {
          Bool = {
            "aws:SecureTransport" = "false"
          }
        }
      }
    ]
  })
}

resource "aws_security_group" "$volume" {
  name        = "${var.project}-${var.application}-${local.stage}-$volume"
  description = "Efs mount targets"
  vpc_id      = data.terraform_remote_state.shared.outputs.vpc_id
  tags = {
    Name = "${var.project}-${var.application}-${local.stage}-$volume"
  }
}

resource "aws_vpc_security_group_ingress_rule" "$volume" {
  security_group_id = aws_security_group.$volume.id
  cidr_ipv4         = data.terraform_remote_state.shared.outputs.vpc_cidr_block
  ip_protocol       = "tcp"
  from_port         = 2049
  to_port           = 2049
}

resource "aws_efs_mount_target" "$volume" {
  for_each        = zipmap(data.terraform_remote_state.shared.outputs.availability_zones, data.terraform_remote_state.shared.outputs.private_subnets)
  file_system_id  = aws_efs_file_system.$volume.id
  subnet_id       = each.value
  security_groups = [aws_security_group.$volume.id]
}

resource "aws_efs_access_point" "$volume" {
  file_system_id = aws_efs_file_system.$volume.id
  posix_user {
    uid = 1000
    gid = 1000
  }
  root_directory {
    path = "/$volume"
    creation_info {
      owner_uid   = 1000
      owner_gid   = 1000
      permissions = "0755"
    }
  }
  tags = {
    Name = "${var.project}-${var.application}-${local.stage}-$volume-${random_string.random.result}"
  }
}
