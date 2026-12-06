output "cluster_id" {
  description = "Identificador del cluster"
  value       = aws_rds_cluster.this.id
}

output "cluster_arn" {
  description = "ARN del cluster, para la Data API"
  value       = aws_rds_cluster.this.arn
}

output "endpoint_escritura" {
  description = "Endpoint de escritura del cluster"
  value       = aws_rds_cluster.this.endpoint
}

output "endpoint_lectura" {
  description = "Endpoint de lectura del cluster"
  value       = aws_rds_cluster.this.reader_endpoint
}

output "nombre_base" {
  description = "Nombre de la base de datos inicial"
  value       = aws_rds_cluster.this.database_name
}
