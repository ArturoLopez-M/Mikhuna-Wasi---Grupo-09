output "dominio" {
  description = "Dominio de la distribución"
  value       = aws_cloudfront_distribution.this.domain_name
}

output "distribucion_id" {
  description = "ID de la distribución, para invalidar la caché al publicar la web"
  value       = aws_cloudfront_distribution.this.id
}
