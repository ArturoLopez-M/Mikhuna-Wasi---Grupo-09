output "id" {
  description = "Nombre del bucket"
  value       = aws_s3_bucket.this.id
}

output "arn" {
  description = "ARN del bucket"
  value       = aws_s3_bucket.this.arn
}

output "regional_domain_name" {
  description = "Dominio regional del bucket, para el origen de CloudFront"
  value       = aws_s3_bucket.this.bucket_regional_domain_name
}
