output "endpoint" {
  description = "Endpoint del proxy, de lectura y escritura"
  value       = aws_db_proxy.this.endpoint
}

output "endpoint_lectura" {
  description = "Endpoint de solo lectura del proxy; vacío si no hay instancia de lectura"
  value       = one(aws_db_proxy_endpoint.lectura[*].endpoint)
}

output "proxy_arn" {
  description = "ARN del proxy"
  value       = aws_db_proxy.this.arn
}

output "proxy_resource_id" {
  description = "Identificador del proxy para los permisos rds-db:connect de las Lambdas"
  value       = split(":", aws_db_proxy.this.arn)[6]
}
