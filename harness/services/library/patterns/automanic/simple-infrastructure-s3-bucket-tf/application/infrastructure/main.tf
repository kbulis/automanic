locals {
  stage = terraform.workspace
}

resource "terraform_data" "preconditions" {
  lifecycle {
    precondition {
      condition     = length("${var.project}-${var.application}-${local.stage}-$bucket-") + random_string.random.length <= 63
      error_message = "Shorten project, application, stage or bucket; the $bucket bucket's name can't exceed 63 characters."
    }
  }
}

resource "aws_s3_bucket" "$bucket" {
  bucket        = "${var.project}-${var.application}-${local.stage}-$bucket-${random_string.random.result}"
  force_destroy = true
}

resource "aws_s3_bucket_public_access_block" "$bucket" {
  bucket                  = aws_s3_bucket.$bucket.id
  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}
