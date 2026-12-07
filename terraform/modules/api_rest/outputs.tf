output "url" {
  description = "URL base de la etapa de la API REST"
  value       = aws_api_gateway_stage.this.invoke_url
}

output "execution_arn" {
  description = "ARN de ejecución de la API REST"
  value       = aws_api_gateway_rest_api.this.execution_arn
}

output "dominio" {
  description = "Dominio de la API REST, para el origen de CloudFront"
  value       = "${aws_api_gateway_rest_api.this.id}.execute-api.${var.region}.amazonaws.com"
}
