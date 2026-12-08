output "vpc_id" {
  description = "ID de la VPC"
  value       = aws_vpc.this.id
}

output "subredes_privadas" {
  description = "IDs de las subredes privadas, una por zona"
  value       = aws_subnet.privada[*].id
}

output "security_groups" {
  description = "IDs de los grupos de seguridad, por función"
  value = {
    lambdas     = aws_security_group.lambdas.id
    rds_proxy   = aws_security_group.rds_proxy.id
    aurora      = aws_security_group.aurora.id
    elasticache = aws_security_group.elasticache.id
    endpoints   = aws_security_group.endpoints.id
  }
}

output "endpoint_dynamodb_id" {
  description = "ID del endpoint gateway de DynamoDB"
  value       = aws_vpc_endpoint.dynamodb.id
}

output "endpoint_eventbridge_id" {
  description = "ID del endpoint de interfaz de EventBridge"
  value       = aws_vpc_endpoint.eventbridge.id
}
