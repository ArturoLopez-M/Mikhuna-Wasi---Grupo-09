# Bus de eventos del negocio. Los módulos publican lo que pasó y una regla lo
# entrega a la Lambda de Notificaciones, que avisa a las pantallas por el
# WebSocket. Los eventos que no se puedan entregar quedan en una DLQ con alarma.
locals {
  dlq_nombre = "${var.prefijo}-eventos-dlq"
}

resource "aws_cloudwatch_event_bus" "this" {
  name = var.bus_nombre

  tags = { Name = var.bus_nombre }
}

# DLQ compartida por los dos lados: EventBridge deja aquí lo que no pudo entregar y
# Lambda lo que su función no logró procesar tras sus reintentos.
resource "aws_sqs_queue" "dlq" {
  name                      = local.dlq_nombre
  message_retention_seconds = var.retencion_dlq_segundos
  sqs_managed_sse_enabled   = true

  tags = { Name = local.dlq_nombre }
}

data "aws_iam_policy_document" "dlq" {
  statement {
    sid       = "DenegarSinTLS"
    effect    = "Deny"
    actions   = ["sqs:*"]
    resources = [aws_sqs_queue.dlq.arn]

    principals {
      type        = "*"
      identifiers = ["*"]
    }

    condition {
      test     = "Bool"
      variable = "aws:SecureTransport"
      values   = ["false"]
    }
  }

  statement {
    sid       = "PermitirSoloALaReglaDeNotificaciones"
    effect    = "Allow"
    actions   = ["sqs:SendMessage"]
    resources = [aws_sqs_queue.dlq.arn]

    principals {
      type        = "Service"
      identifiers = ["events.amazonaws.com"]
    }

    condition {
      test     = "ArnEquals"
      variable = "aws:SourceArn"
      values   = [aws_cloudwatch_event_rule.notificaciones.arn]
    }
  }
}

resource "aws_sqs_queue_policy" "dlq" {
  queue_url = aws_sqs_queue.dlq.url
  policy    = data.aws_iam_policy_document.dlq.json
}

# Mismo patrón que las DLQ de las colas: cualquier mensaje avisa al equipo por SNS.
resource "aws_cloudwatch_metric_alarm" "dlq" {
  alarm_name          = "${local.dlq_nombre}-con-mensajes"
  alarm_description   = "La DLQ de eventos tiene avisos que no se pudieron entregar a las pantallas"
  namespace           = "AWS/SQS"
  metric_name         = "ApproximateNumberOfMessagesVisible"
  statistic           = "Maximum"
  period              = 60
  evaluation_periods  = 1
  threshold           = 0
  comparison_operator = "GreaterThanThreshold"
  treat_missing_data  = "notBreaching"
  alarm_actions       = [var.sns_topic_arn]

  dimensions = {
    QueueName = aws_sqs_queue.dlq.name
  }
}

# Lambda de Notificaciones, fuera de la VPC: no usa la base, solo DynamoDB y el WebSocket.
module "notificaciones" {
  source = "../lambda_funcion"

  prefijo          = var.prefijo
  nombre           = "notificaciones"
  codigo_dir       = "${path.root}/../backend/dist/notificaciones"
  memoria_mb       = 256
  timeout_segundos = 10

  log_group_arn    = var.log_group_arn
  log_group_nombre = var.log_group_nombre

  variables_entorno = {
    NODE_ENV           = "production"
    CONNECTIONS_TABLE  = var.conexiones_tabla_nombre
    WEBSOCKET_ENDPOINT = var.websocket_endpoint_https
  }

  permisos = {
    ConsultarConexiones = {
      acciones = ["dynamodb:Query"]
      recursos = [var.conexiones_tabla_arn, "${var.conexiones_tabla_arn}/index/*"]
    }
    BorrarConexionesCerradas = {
      acciones = ["dynamodb:DeleteItem"]
      recursos = [var.conexiones_tabla_arn]
    }
    AvisarALasPantallas = {
      acciones = ["execute-api:ManageConnections"]
      recursos = ["${var.websocket_execution_arn}/${var.etapa}/POST/@connections/*"]
    }
    DejarFallosEnLaDlq = {
      acciones = ["sqs:SendMessage"]
      recursos = [aws_sqs_queue.dlq.arn]
    }
  }
}

# Una sola regla: lleva a Notificaciones los eventos de negocio y nada más.
resource "aws_cloudwatch_event_rule" "notificaciones" {
  name           = "${var.prefijo}-notificaciones"
  description    = "Entrega los eventos de negocio a la Lambda de Notificaciones"
  event_bus_name = aws_cloudwatch_event_bus.this.name

  event_pattern = jsonencode({
    source        = [var.fuente_eventos]
    "detail-type" = var.tipos_evento
  })
}

resource "aws_cloudwatch_event_target" "notificaciones" {
  rule           = aws_cloudwatch_event_rule.notificaciones.name
  event_bus_name = aws_cloudwatch_event_bus.this.name
  target_id      = "notificaciones"
  arn            = module.notificaciones.function_arn

  retry_policy {
    maximum_retry_attempts       = 3
    maximum_event_age_in_seconds = 300
  }

  dead_letter_config {
    arn = aws_sqs_queue.dlq.arn
  }
}

resource "aws_lambda_permission" "eventbridge" {
  statement_id  = "InvocarDesdeEventBridge"
  action        = "lambda:InvokeFunction"
  function_name = module.notificaciones.function_name
  principal     = "events.amazonaws.com"
  source_arn    = aws_cloudwatch_event_rule.notificaciones.arn
}

# EventBridge invoca de forma asíncrona: si la función falla, Lambda reintenta y luego
# deja el evento en la misma DLQ.
resource "aws_lambda_function_event_invoke_config" "notificaciones" {
  function_name          = module.notificaciones.function_name
  maximum_retry_attempts = 2

  destination_config {
    on_failure {
      destination = aws_sqs_queue.dlq.arn
    }
  }
}
