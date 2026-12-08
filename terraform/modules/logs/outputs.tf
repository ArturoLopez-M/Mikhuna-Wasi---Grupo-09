output "kms_key_arn" {
  description = "ARN de la clave KMS de los logs"
  value       = aws_kms_key.logs.arn
}

output "log_group_arns" {
  description = "ARN de cada log group, por nombre"
  value       = { for nombre, grupo in aws_cloudwatch_log_group.this : nombre => grupo.arn }
}
