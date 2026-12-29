output "cloudtrail_arn" {
  description = "Arn of the trail recording the account's activity"
  value       = aws_cloudtrail.shared.arn
}

output "cloudtrail_bucket_name" {
  description = "S3 bucket the trail's logs are kept in"
  value       = data.aws_s3_bucket.cloudtrail.bucket
}
