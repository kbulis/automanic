output "email_domain" {
  description = "Domain ses receives emails for"
  value       = local.email_domain
}

output "recipients" {
  description = "Addresses emails can be forwarded to"
  value       = local.recipients
}
