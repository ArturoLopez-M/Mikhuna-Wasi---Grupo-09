output "topic_arn" {
  description = "ARN del tema SNS de alertas de CloudFront, en us-east-1"
  value       = aws_sns_topic.this.arn
}
