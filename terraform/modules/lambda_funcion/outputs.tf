output "function_name" {
  description = "Nombre de la función"
  value       = aws_lambda_function.this.function_name
}

output "function_arn" {
  description = "ARN de la función"
  value       = aws_lambda_function.this.arn
}

output "invoke_arn" {
  description = "ARN de invocación, para API Gateway"
  value       = aws_lambda_function.this.invoke_arn
}

output "role_name" {
  description = "Nombre del rol de la función"
  value       = aws_iam_role.this.name
}
