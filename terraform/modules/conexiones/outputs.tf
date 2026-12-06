output "tabla_nombre" {
  description = "Nombre de la tabla Conexiones"
  value       = aws_dynamodb_table.conexiones.name
}

output "tabla_arn" {
  description = "ARN de la tabla Conexiones"
  value       = aws_dynamodb_table.conexiones.arn
}
