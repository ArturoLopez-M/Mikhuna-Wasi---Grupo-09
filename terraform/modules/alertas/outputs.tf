output "topic_arn" {
  description = "ARN del tema SNS de alertas del equipo técnico"
  value       = aws_sns_topic.this.arn
}
