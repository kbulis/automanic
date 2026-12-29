locals {
  guardduty_alert_severity = 7
  guardduty_features = {
    "S3_DATA_EVENTS"         = "ENABLED"
    "EKS_AUDIT_LOGS"         = "ENABLED"
    "RDS_LOGIN_EVENTS"       = "ENABLED"
    "AI_PROTECTION"          = "DISABLED"
    "EBS_MALWARE_PROTECTION" = "DISABLED"
    "LAMBDA_NETWORK_LOGS"    = "DISABLED"
    "RUNTIME_MONITORING"     = "DISABLED"
  }
}

resource "aws_guardduty_detector" "shared" {
  enable = true
}

resource "aws_guardduty_detector_feature" "shared" {
  for_each    = local.guardduty_features
  detector_id = aws_guardduty_detector.shared.id
  name        = each.key
  status      = each.value
}

resource "aws_sns_topic" "guardduty" {
  name = "${var.project}-guardduty-findings"
}

resource "aws_sns_topic_policy" "guardduty" {
  arn = aws_sns_topic.guardduty.arn
  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Effect = "Allow"
      Principal = {
        Service = "events.amazonaws.com"
      }
      Action   = "sns:Publish"
      Resource = aws_sns_topic.guardduty.arn
    }]
  })
}

resource "aws_cloudwatch_event_rule" "guardduty" {
  name        = "${var.project}-guardduty-findings"
  description = "Sends guardduty's serious findings to sns"
  event_pattern = jsonencode({
    source      = ["aws.guardduty"]
    detail-type = ["GuardDuty Finding"]
    detail = {
      severity = [{ numeric = [">=", local.guardduty_alert_severity] }]
    }
  })
}

resource "aws_cloudwatch_event_target" "guardduty" {
  rule = aws_cloudwatch_event_rule.guardduty.name
  arn  = aws_sns_topic.guardduty.arn
  depends_on = [
    aws_sns_topic_policy.guardduty
  ]
}
