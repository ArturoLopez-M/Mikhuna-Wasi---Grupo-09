# Certificado de ACM para el dominio propio de CloudFront. Debe crearse en us-east-1.
# La validación es por DNS: hay que crear los registros de `validacion_dns` en el
# proveedor del dominio mientras el apply espera.
resource "aws_acm_certificate" "this" {
  domain_name       = var.dominio
  validation_method = "DNS"

  lifecycle {
    create_before_destroy = true
  }

  tags = { Name = var.dominio }
}

resource "aws_acm_certificate_validation" "this" {
  certificate_arn = aws_acm_certificate.this.arn

  timeouts {
    create = "75m"
  }
}
