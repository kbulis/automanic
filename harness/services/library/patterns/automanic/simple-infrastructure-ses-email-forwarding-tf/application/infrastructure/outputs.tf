output "rule_set_name_emails" {
  description = "SES receipt rule set to activate for emails"
  value       = aws_ses_receipt_rule_set.emails.rule_set_name
}

output "function_name_forwarder" {
  description = "Lambda function forwarding emails"
  value       = aws_lambda_function.forwarder.function_name
}
