# Una cola estándar por módulo de escritura, cada una con su propia DLQ.
# Cifrado en reposo con SSE-SQS, administrado por SQS: la clave KMS del módulo
# logs solo autoriza a CloudWatch Logs y no sirve para SQS.
resource "aws_sqs_queue" "dlq" {
  for_each = var.modulos

  name                      = "${var.prefijo}-${each.key}-dlq"
  message_retention_seconds = var.retencion_dlq_segundos
  sqs_managed_sse_enabled   = true

  tags = { Name = "${var.prefijo}-${each.key}-dlq" }
}

resource "aws_sqs_queue" "this" {
  for_each = var.modulos

  name                       = "${var.prefijo}-${each.key}"
  visibility_timeout_seconds = var.visibility_timeout_segundos
  message_retention_seconds  = var.retencion_segundos
  sqs_managed_sse_enabled    = true

  redrive_policy = jsonencode({
    deadLetterTargetArn = aws_sqs_queue.dlq[each.key].arn
    maxReceiveCount     = var.max_receive_count
  })

  tags = { Name = "${var.prefijo}-${each.key}" }
}

# Sin acceso público: las colas solo se usan por IAM y siempre con TLS.
data "aws_iam_policy_document" "solo_tls" {
  for_each = merge(
    { for k, q in aws_sqs_queue.this : k => q.arn },
    { for k, q in aws_sqs_queue.dlq : "${k}-dlq" => q.arn },
  )

  statement {
    sid       = "DenegarSinTLS"
    effect    = "Deny"
    actions   = ["sqs:*"]
    resources = [each.value]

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
}

resource "aws_sqs_queue_policy" "this" {
  for_each = aws_sqs_queue.this

  queue_url = each.value.url
  policy    = data.aws_iam_policy_document.solo_tls[each.key].json
}

resource "aws_sqs_queue_policy" "dlq" {
  for_each = aws_sqs_queue.dlq

  queue_url = each.value.url
  policy    = data.aws_iam_policy_document.solo_tls["${each.key}-dlq"].json
}

# Cualquier mensaje en una DLQ avisa al equipo por SNS.
resource "aws_cloudwatch_metric_alarm" "dlq" {
  for_each = aws_sqs_queue.dlq

  alarm_name          = "${var.prefijo}-${each.key}-dlq-con-mensajes"
  alarm_description   = "La DLQ de ${each.key} tiene mensajes que fallaron ${var.max_receive_count} veces"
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
    QueueName = each.value.name
  }
}
