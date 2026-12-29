resource "aws_ecr_repository" "$application" {
  name                 = "${var.project}/$application"
  image_tag_mutability = "MUTABLE"
  force_delete         = true
  image_scanning_configuration {
    scan_on_push = true
  }
}

resource "aws_ecr_lifecycle_policy" "$application" {
  repository = aws_ecr_repository.$application.name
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
