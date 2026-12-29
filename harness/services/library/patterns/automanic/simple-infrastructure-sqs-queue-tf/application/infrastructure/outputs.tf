output "queue_url_$queue" {
  description = "SQS queue for $purpose"
  value       = aws_sqs_queue.$queue.url
}
