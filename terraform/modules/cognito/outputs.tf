output "user_pool_id" {
  description = "ID del User Pool"
  value       = aws_cognito_user_pool.this.id
}

output "user_pool_arn" {
  description = "ARN del User Pool, para el autorizador de API Gateway REST"
  value       = aws_cognito_user_pool.this.arn
}

output "client_id" {
  description = "ID del cliente de la aplicación web"
  value       = aws_cognito_user_pool_client.web.id
}
