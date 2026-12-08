output "colas" {
  description = "URL y ARN de cada cola principal, por módulo"
  value       = { for k, q in aws_sqs_queue.this : k => { url = q.url, arn = q.arn, nombre = q.name } }
}

output "dlqs" {
  description = "URL y ARN de la DLQ de cada módulo"
  value       = { for k, q in aws_sqs_queue.dlq : k => { url = q.url, arn = q.arn, nombre = q.name } }
}
