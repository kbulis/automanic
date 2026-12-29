output "bucket_name_$bucket" {
  description = "S3 bucket for $purpose"
  value       = aws_s3_bucket.$bucket.bucket
}
