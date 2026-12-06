output "endpoint_principal" {
  description = "Endpoint de escritura del grupo de replicación"
  value       = aws_elasticache_replication_group.this.primary_endpoint_address
}

output "endpoint_lectura" {
  description = "Endpoint de lectura del grupo de replicación"
  value       = aws_elasticache_replication_group.this.reader_endpoint_address
}

output "puerto" {
  description = "Puerto de Redis"
  value       = aws_elasticache_replication_group.this.port
}
