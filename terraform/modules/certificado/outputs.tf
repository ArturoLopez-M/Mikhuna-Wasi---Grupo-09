output "certificado_arn" {
  description = "ARN del certificado validado"
  value       = aws_acm_certificate_validation.this.certificate_arn
}

output "validacion_dns" {
  description = "Registros DNS que hay que crear para validar el certificado"
  value = [
    for o in aws_acm_certificate.this.domain_validation_options : {
      nombre = o.resource_record_name
      tipo   = o.resource_record_type
      valor  = o.resource_record_value
    }
  ]
}
