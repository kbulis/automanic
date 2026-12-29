locals {
  cloudtrail_name               = "${var.project}-cloudtrail"
  cloudtrail_log_retention_days = 400
}

data "aws_caller_identity" "me" {
}

data "aws_s3_bucket" "cloudtrail" {
  bucket = "${var.company}-infrastructure-cloudtrail"
}

resource "aws_s3_bucket_public_access_block" "cloudtrail" {
  bucket                  = data.aws_s3_bucket.cloudtrail.id
  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
  skip_destroy            = true
}

resource "aws_s3_bucket_object_lock_configuration" "cloudtrail" {
  bucket = data.aws_s3_bucket.cloudtrail.id
  rule {
    default_retention {
      mode = "GOVERNANCE"
      days = local.cloudtrail_log_retention_days
    }
  }
}

resource "aws_s3_bucket_lifecycle_configuration" "cloudtrail" {
  bucket = data.aws_s3_bucket.cloudtrail.id
  rule {
    id     = "expire-logs"
    status = "Enabled"
    filter {
    }
    expiration {
      days = local.cloudtrail_log_retention_days
    }
    noncurrent_version_expiration {
      noncurrent_days = 1
    }
  }
}

resource "aws_s3_bucket_policy" "cloudtrail" {
  bucket = data.aws_s3_bucket.cloudtrail.id
  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Effect = "Allow"
        Principal = {
          Service = "cloudtrail.amazonaws.com"
        }
        Action   = "s3:GetBucketAcl"
        Resource = data.aws_s3_bucket.cloudtrail.arn
        Condition = {
          StringEquals = {
            "aws:SourceArn" = "arn:aws:cloudtrail:${var.region}:${data.aws_caller_identity.me.account_id}:trail/${local.cloudtrail_name}"
          }
        }
      },
      {
        Effect = "Allow"
        Principal = {
          Service = "cloudtrail.amazonaws.com"
        }
        Action   = "s3:PutObject"
        Resource = "${data.aws_s3_bucket.cloudtrail.arn}/AWSLogs/${data.aws_caller_identity.me.account_id}/*"
        Condition = {
          StringEquals = {
            "aws:SourceArn" = "arn:aws:cloudtrail:${var.region}:${data.aws_caller_identity.me.account_id}:trail/${local.cloudtrail_name}"
            "s3:x-amz-acl"  = "bucket-owner-full-control"
          }
        }
      },
      {
        Effect    = "Deny"
        Principal = "*"
        Action    = "s3:PutObject"
        Resource  = "${data.aws_s3_bucket.cloudtrail.arn}/*"
        Condition = {
          BoolIfExists = {
            "aws:PrincipalIsAWSService" = "false"
          }
        }
      },
      {
        Effect    = "Deny"
        Principal = "*"
        Action = [
          "s3:BypassGovernanceRetention",
          "s3:DeleteObject",
          "s3:DeleteObjectVersion"
        ]
        Resource = "${data.aws_s3_bucket.cloudtrail.arn}/*"
      }
    ]
  })
  depends_on = [
    aws_s3_bucket_public_access_block.cloudtrail
  ]
}

resource "aws_cloudtrail" "shared" {
  name                          = local.cloudtrail_name
  s3_bucket_name                = data.aws_s3_bucket.cloudtrail.id
  is_multi_region_trail         = true
  include_global_service_events = true
  enable_log_file_validation    = true
  depends_on = [
    aws_s3_bucket_object_lock_configuration.cloudtrail,
    aws_s3_bucket_policy.cloudtrail
  ]
}
