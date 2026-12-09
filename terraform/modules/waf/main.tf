# Web ACL para CloudFront: tres grupos de reglas administradas por AWS y un límite
# de peticiones por IP (informe: bloquea patrones de ataque conocidos y limita las
# peticiones excesivas). Debe crearse en us-east-1.
locals {
  grupos_administrados = {
    CommonRuleSet         = { prioridad = 10, nombre = "AWSManagedRulesCommonRuleSet" }
    KnownBadInputsRuleSet = { prioridad = 20, nombre = "AWSManagedRulesKnownBadInputsRuleSet" }
    IpReputationList      = { prioridad = 30, nombre = "AWSManagedRulesAmazonIpReputationList" }
  }
}

resource "aws_wafv2_web_acl" "this" {
  #checkov:skip=CKV_AWS_192:Falso positivo: AWSManagedRulesKnownBadInputsRuleSet (protección Log4j) está incluido en el bloque dynamic de grupos administrados

  # WAF solo acepta letras sin tilde en description (patrón [\w+=:#@/\-,.\s]).
  name        = "${var.prefijo}-waf"
  description = "Protege el CloudFront de ${var.prefijo}"
  scope       = "CLOUDFRONT"

  default_action {
    allow {}
  }

  dynamic "rule" {
    for_each = local.grupos_administrados

    content {
      name     = rule.value.nombre
      priority = rule.value.prioridad

      override_action {
        none {}
      }

      statement {
        managed_rule_group_statement {
          vendor_name = "AWS"
          name        = rule.value.nombre
        }
      }

      visibility_config {
        cloudwatch_metrics_enabled = true
        sampled_requests_enabled   = true
        metric_name                = "${var.prefijo}-${rule.key}"
      }
    }
  }

  rule {
    name     = "LimitePorIp"
    priority = 40

    action {
      block {}
    }

    statement {
      rate_based_statement {
        limit              = var.limite_por_ip
        aggregate_key_type = "IP"
      }
    }

    visibility_config {
      cloudwatch_metrics_enabled = true
      sampled_requests_enabled   = true
      metric_name                = "${var.prefijo}-LimitePorIp"
    }
  }

  visibility_config {
    cloudwatch_metrics_enabled = true
    sampled_requests_enabled   = true
    metric_name                = "${var.prefijo}-waf"
  }

  tags = { Name = "${var.prefijo}-waf" }
}

# Registro de las peticiones en CloudWatch Logs, sin guardar la cabecera Authorization
# ni el query string, donde viaja el token del WebSocket.
resource "aws_wafv2_web_acl_logging_configuration" "this" {
  resource_arn            = aws_wafv2_web_acl.this.arn
  log_destination_configs = [var.log_group_arn]

  redacted_fields {
    single_header {
      name = "authorization"
    }
  }

  redacted_fields {
    query_string {}
  }
}
