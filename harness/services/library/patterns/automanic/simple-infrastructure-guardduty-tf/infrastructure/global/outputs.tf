output "guardduty_detector_id" {
  description = "Guardduty detector watching the account in the project's region"
  value       = aws_guardduty_detector.shared.id
}

output "guardduty_topic_arn" {
  description = "Sns topic guardduty's serious findings are sent to"
  value       = aws_sns_topic.guardduty.arn
}
