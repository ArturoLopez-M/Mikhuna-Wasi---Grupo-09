output "bus_nombre" {
  description = "Nombre del bus de eventos"
  value       = aws_cloudwatch_event_bus.this.name
}

output "bus_arn" {
  description = "ARN del bus de eventos"
  value       = aws_cloudwatch_event_bus.this.arn
}

output "dlq_url" {
  description = "URL de la DLQ de eventos"
  value       = aws_sqs_queue.dlq.url
}

output "notificaciones_function_name" {
  description = "Nombre de la Lambda de Notificaciones"
  value       = module.notificaciones.function_name
}
