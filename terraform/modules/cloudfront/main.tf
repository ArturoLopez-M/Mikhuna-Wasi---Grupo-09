# Entrada única del sistema: la web estática desde S3 y la API REST y el WebSocket
# por el mismo dominio, todo detrás del WAF.
locals {
  # Políticas administradas de CloudFront (los IDs son fijos y públicos).
  cache_optimizada          = "658327ea-f89d-4fab-a63d-7e88639e58f6" # Managed-CachingOptimized
  cache_desactivada         = "4135ea2d-6df8-44a3-9df3-4b5a84be39ad" # Managed-CachingDisabled
  origen_todo_menos_el_host = "b689b0a8-53d0-40ab-baf2-68738e2966ac" # Managed-AllViewerExceptHostHeader
  cabeceras_seguridad       = "67f7725c-6f97-4210-82d7-5512b31e9d03" # Managed-SecurityHeadersPolicy

  origen_s3  = "s3-web"
  origen_api = "api-rest"
  origen_ws  = "api-websocket"

  con_dominio_propio = var.dominio != ""
}

resource "aws_cloudfront_origin_access_control" "s3" {
  name                              = "${var.prefijo}-s3"
  description                       = "Acceso de CloudFront al bucket de la web"
  origin_access_control_origin_type = "s3"
  signing_behavior                  = "always"
  signing_protocol                  = "sigv4"
}

resource "aws_cloudfront_distribution" "this" {
  #checkov:skip=CKV_AWS_174:Sin dominio propio se usa el certificado por defecto de CloudFront, que fija TLSv1; con dominio propio el código ya exige TLSv1.2_2021
  #checkov:skip=CKV_AWS_310:El failover de origen requiere un segundo bucket replicado en otra región; el informe no lo contempla
  #checkov:skip=CKV_AWS_374:Sin restricción geográfica a propósito: bloquear por país afectaría a usuarios con VPN o de viaje; el WAF limita la tasa por IP
  #checkov:skip=CKV2_AWS_47:Falso positivo: el WAF asociado sí incluye AWSManagedRulesKnownBadInputsRuleSet, pero en un bloque dynamic que Checkov no resuelve
  #checkov:skip=CKV2_AWS_32:Falso positivo: la distribución usa la política administrada de cabeceras por su ID, y Checkov solo reconoce referencias a un recurso o data source

  comment             = "Mikhuna Wasi ${var.prefijo}"
  enabled             = true
  is_ipv6_enabled     = true
  default_root_object = "index.html"
  price_class         = var.clase_de_precio
  web_acl_id          = var.web_acl_arn
  aliases             = local.con_dominio_propio ? [var.dominio] : []

  origin {
    origin_id                = local.origen_s3
    domain_name              = var.bucket_dominio_regional
    origin_access_control_id = aws_cloudfront_origin_access_control.s3.id
  }

  origin {
    origin_id   = local.origen_api
    domain_name = var.api_rest_dominio
    origin_path = "/${var.etapa}"

    custom_origin_config {
      http_port              = 80
      https_port             = 443
      origin_protocol_policy = "https-only"
      origin_ssl_protocols   = ["TLSv1.2"]
    }
  }

  origin {
    origin_id   = local.origen_ws
    domain_name = var.api_websocket_dominio

    custom_origin_config {
      http_port              = 80
      https_port             = 443
      origin_protocol_policy = "https-only"
      origin_ssl_protocols   = ["TLSv1.2"]
    }
  }

  # La API REST: sin caché, con todas las cabeceras (incluido Authorization) y los
  # query strings. La etapa se agrega como origin path.
  ordered_cache_behavior {
    path_pattern             = "/api/v1/*"
    target_origin_id         = local.origen_api
    viewer_protocol_policy   = "https-only"
    allowed_methods          = ["GET", "HEAD", "OPTIONS", "PUT", "POST", "PATCH", "DELETE"]
    cached_methods           = ["GET", "HEAD"]
    cache_policy_id          = local.cache_desactivada
    origin_request_policy_id = local.origen_todo_menos_el_host

    response_headers_policy_id = local.cabeceras_seguridad
  }

  # El WebSocket se abre en /<etapa>, la misma ruta que espera la API, y el token
  # viaja en el query string.
  ordered_cache_behavior {
    path_pattern             = "/${var.etapa}"
    target_origin_id         = local.origen_ws
    viewer_protocol_policy   = "https-only"
    allowed_methods          = ["GET", "HEAD"]
    cached_methods           = ["GET", "HEAD"]
    cache_policy_id          = local.cache_desactivada
    origin_request_policy_id = local.origen_todo_menos_el_host
  }

  default_cache_behavior {
    target_origin_id       = local.origen_s3
    viewer_protocol_policy = "redirect-to-https"
    allowed_methods        = ["GET", "HEAD"]
    cached_methods         = ["GET", "HEAD"]
    compress               = true
    cache_policy_id        = local.cache_optimizada

    response_headers_policy_id = local.cabeceras_seguridad
  }

  restrictions {
    geo_restriction {
      restriction_type = "none"
    }
  }

  viewer_certificate {
    cloudfront_default_certificate = !local.con_dominio_propio
    acm_certificate_arn            = local.con_dominio_propio ? var.certificado_arn : null
    ssl_support_method             = local.con_dominio_propio ? "sni-only" : null
    minimum_protocol_version       = local.con_dominio_propio ? "TLSv1.2_2021" : null
  }

  tags = { Name = "${var.prefijo}-cloudfront" }
}

# El bucket solo se lee desde esta distribución, firmada con OAC.
data "aws_iam_policy_document" "bucket" {
  statement {
    sid       = "LecturaSoloDesdeCloudFront"
    effect    = "Allow"
    actions   = ["s3:GetObject"]
    resources = ["${var.bucket_arn}/*"]

    principals {
      type        = "Service"
      identifiers = ["cloudfront.amazonaws.com"]
    }

    condition {
      test     = "StringEquals"
      variable = "AWS:SourceArn"
      values   = [aws_cloudfront_distribution.this.arn]
    }
  }
}

resource "aws_s3_bucket_policy" "this" {
  bucket = var.bucket_id
  policy = data.aws_iam_policy_document.bucket.json
}
