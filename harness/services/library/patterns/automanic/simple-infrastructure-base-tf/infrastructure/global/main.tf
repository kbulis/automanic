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

resource "aws_ecr_repository" "deploy" {
  name                 = "${var.project}/deploy"
  image_tag_mutability = "MUTABLE"
  force_delete         = true
  image_scanning_configuration {
    scan_on_push = true
  }
}

resource "aws_ecr_lifecycle_policy" "deploy" {
  repository = aws_ecr_repository.deploy.name
  policy = jsonencode({
    rules = [{
      rulePriority = 1
      description  = "Expire images no tag names anymore"
      selection = {
        tagStatus   = "untagged"
        countType   = "sinceImagePushed"
        countUnit   = "days"
        countNumber = 1
      }
      action = {
        type = "expire"
      }
    }]
  })
}
