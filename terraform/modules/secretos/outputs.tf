output "secret_arn" {
  description = "ARN del secreto con la credencial de Aurora"
  value       = aws_secretsmanager_secret.aurora.arn
}

output "usuario" {
  description = "Usuario administrador de la base"
  value       = var.usuario
}

output "password" {
  description = "Contraseña del usuario administrador"
  value       = random_password.aurora.result
  sensitive   = true
}
