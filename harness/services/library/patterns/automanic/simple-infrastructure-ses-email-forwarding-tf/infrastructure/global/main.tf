locals {
  email_domain = var.email_domain
  recipients   = [for address in split(",", var.recipients) : trimspace(address)]
}

data "aws_route53_zone" "emails" {
  name         = "${local.email_domain}."
  private_zone = false
}

resource "aws_ses_domain_identity" "emails" {
  domain = local.email_domain
}

resource "aws_ses_email_identity" "emails_recipients" {
  for_each = toset(local.recipients)
  email    = each.value
}

resource "aws_route53_record" "emails_verification" {
  zone_id = data.aws_route53_zone.emails.zone_id
  name    = "_amazonses.${local.email_domain}"
  type    = "TXT"
  ttl     = 600
  records = [
    aws_ses_domain_identity.emails.verification_token
  ]
}

resource "aws_ses_domain_identity_verification" "emails" {
  domain = aws_ses_domain_identity.emails.id
  depends_on = [
    aws_route53_record.emails_verification
  ]
}

resource "aws_ses_domain_dkim" "emails" {
  domain = aws_ses_domain_identity.emails.domain
}

resource "aws_route53_record" "emails_dkim" {
  count   = 3
  zone_id = data.aws_route53_zone.emails.zone_id
  name    = "${aws_ses_domain_dkim.emails.dkim_tokens[count.index]}._domainkey.${local.email_domain}"
  type    = "CNAME"
  ttl     = 600
  records = [
    "${aws_ses_domain_dkim.emails.dkim_tokens[count.index]}.dkim.amazonses.com"
  ]
}

resource "aws_route53_record" "emails_mx" {
  zone_id = data.aws_route53_zone.emails.zone_id
  name    = local.email_domain
  type    = "MX"
  ttl     = 600
  records = [
    "10 inbound-smtp.${var.region}.amazonaws.com"
  ]
}
