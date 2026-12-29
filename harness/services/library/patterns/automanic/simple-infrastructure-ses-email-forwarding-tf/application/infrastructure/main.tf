locals {
  stage = terraform.workspace
}

data "aws_caller_identity" "me" {
}

locals {
  email_domain = data.terraform_remote_state.global.outputs.email_domain
  recipients   = data.terraform_remote_state.global.outputs.recipients
}

data "terraform_remote_state" "global" {
  backend   = "s3"
  workspace = "common"
  config = {
    bucket               = "${var.company}-infrastructure-state"
    workspace_key_prefix = "${var.project}/${var.region}/global"
    key                  = "terraform.tfstate"
    region               = var.state_bucket_region
  }
}

resource "terraform_data" "preconditions" {
  lifecycle {
    precondition {
      condition     = length("${var.project}-${var.application}-${local.stage}-emails") < 64
      error_message = "Shorten project, application or stage; ses receipt rule set names must be shorter than 64 characters."
    }
    precondition {
      condition     = length("${var.project}-${local.stage}-emails-forwarder-") + random_string.random.length <= 64
      error_message = "Shorten project or stage; lambda function and iam role names can't exceed 64 characters."
    }
  }
}

resource "aws_sqs_queue" "$queue" {
  visibility_timeout_seconds = 120
  message_retention_seconds  = 604800
}

resource "aws_sqs_queue_policy" "emails" {
  queue_url = aws_sqs_queue.$queue.id
  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Effect = "Allow"
      Principal = {
        Service = "s3.amazonaws.com"
      }
      Action   = "sqs:SendMessage"
      Resource = aws_sqs_queue.$queue.arn
      Condition = {
        ArnEquals = {
          "aws:SourceArn" = aws_s3_bucket.$bucket.arn
        }
        StringEquals = {
          "aws:SourceAccount" = data.aws_caller_identity.me.account_id
        }
      }
    }]
  })
}

resource "aws_s3_bucket_notification" "emails" {
  bucket = aws_s3_bucket.$bucket.id
  queue {
    queue_arn     = aws_sqs_queue.$queue.arn
    events        = ["s3:ObjectCreated:*"]
    filter_prefix = "incoming/"
  }
  depends_on = [
    aws_sqs_queue_policy.emails
  ]
}

resource "aws_s3_bucket_policy" "emails" {
  bucket = aws_s3_bucket.$bucket.id
  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Effect = "Allow"
      Principal = {
        Service = "ses.amazonaws.com"
      }
      Action = [
        "s3:PutObject"
      ]
      Resource = [
        "${aws_s3_bucket.$bucket.arn}/incoming/*"
      ]
      Condition = {
        ArnEquals = {
          "aws:SourceArn" = "arn:aws:ses:${var.region}:${data.aws_caller_identity.me.account_id}:receipt-rule-set/${aws_ses_receipt_rule_set.emails.rule_set_name}:receipt-rule/record-emails-to-s3"
        }
        StringEquals = {
          "aws:SourceAccount" = data.aws_caller_identity.me.account_id
        }
      }
    }]
  })
}

resource "aws_s3_bucket_lifecycle_configuration" "emails" {
  bucket = aws_s3_bucket.$bucket.id
  rule {
    id     = "expire-incoming"
    status = "Enabled"
    filter {
      prefix = "incoming/"
    }
    expiration {
      days = 30
    }
  }
}

resource "aws_ses_receipt_rule_set" "emails" {
  rule_set_name = "${var.project}-${var.application}-${local.stage}-emails"
}

resource "aws_ses_receipt_rule" "emails" {
  name          = "record-emails-to-s3"
  rule_set_name = aws_ses_receipt_rule_set.emails.rule_set_name
  enabled       = true
  scan_enabled  = true
  recipients = [
    local.email_domain
  ]
  s3_action {
    bucket_name       = aws_s3_bucket.$bucket.id
    object_key_prefix = "incoming/"
    position          = 1
  }
  depends_on = [
    aws_s3_bucket_policy.emails
  ]
}

resource "aws_s3_object" "forwarder_configuration" {
  bucket       = aws_s3_bucket.$bucket.id
  key          = "configuration/${local.email_domain}.json"
  source       = "${path.module}/configuration.json"
  content_type = "application/json"
  lifecycle {
    ignore_changes = [
      source,
      etag
    ]
  }
}

resource "aws_iam_role" "forwarder" {
  name = "${var.project}-${local.stage}-emails-forwarder-${random_string.random.result}"
  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Effect = "Allow"
      Principal = {
        Service = "lambda.amazonaws.com"
      }
      Action = "sts:AssumeRole"
    }]
  })
}

resource "aws_cloudwatch_log_group" "forwarder" {
  name              = "/aws/lambda/${var.project}-${local.stage}-emails-forwarder-${random_string.random.result}"
  retention_in_days = 30
}

resource "aws_iam_role_policy" "forwarder" {
  name = "forwarder"
  role = aws_iam_role.forwarder.id
  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Effect = "Allow"
        Action = [
          "logs:CreateLogStream",
          "logs:PutLogEvents"
        ]
        Resource = "${aws_cloudwatch_log_group.forwarder.arn}:*"
      },
      {
        Effect = "Allow"
        Action = [
          "s3:GetObject"
        ]
        Resource = [
          "${aws_s3_bucket.$bucket.arn}/${aws_s3_object.forwarder_configuration.key}",
          "${aws_s3_bucket.$bucket.arn}/incoming/*"
        ]
      },
      {
        Effect = "Allow"
        Action = [
          "s3:ListBucket"
        ]
        Resource = aws_s3_bucket.$bucket.arn
      },
      {
        Effect = "Allow"
        Action = [
          "sqs:ReceiveMessage",
          "sqs:DeleteMessage",
          "sqs:ChangeMessageVisibility",
          "sqs:GetQueueAttributes"
        ]
        Resource = aws_sqs_queue.$queue.arn
      },
      {
        Effect = "Allow"
        Action = [
          "ses:SendEmail",
          "ses:SendRawEmail"
        ]
        Resource = concat(
          ["arn:aws:ses:${var.region}:${data.aws_caller_identity.me.account_id}:identity/${local.email_domain}"],
          [for address in local.recipients : "arn:aws:ses:${var.region}:${data.aws_caller_identity.me.account_id}:identity/${address}"]
        )
      }
    ]
  })
}

data "archive_file" "forwarder" {
  type        = "zip"
  source_file = "${path.module}/forwarder.py"
  output_path = "${path.module}/forwarder.zip"
}

resource "aws_lambda_function" "forwarder" {
  function_name    = "${var.project}-${local.stage}-emails-forwarder-${random_string.random.result}"
  role             = aws_iam_role.forwarder.arn
  runtime          = "python3.14"
  handler          = "forwarder.handler"
  filename         = data.archive_file.forwarder.output_path
  source_code_hash = data.archive_file.forwarder.output_base64sha256
  memory_size      = 256
  timeout          = 30
  environment {
    variables = {
      CONFIGURATION_PATH = aws_s3_object.forwarder_configuration.key
      EMAIL_BUCKET       = aws_s3_bucket.$bucket.bucket
    }
  }
  logging_config {
    log_format = "Text"
    log_group  = aws_cloudwatch_log_group.forwarder.name
  }
  depends_on = [
    aws_iam_role_policy.forwarder
  ]
}

resource "aws_lambda_event_source_mapping" "forwarder" {
  event_source_arn = aws_sqs_queue.$queue.arn
  function_name    = aws_lambda_function.forwarder.arn
  batch_size       = 1
  enabled          = true
}
