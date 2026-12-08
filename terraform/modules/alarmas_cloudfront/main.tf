# Las métricas de CloudFront solo existen en us-east-1, así que su alarma y el tema SNS
# que la recibe también van allí. El tema es independiente del de us-east-2 porque una
# alarma solo puede publicar en un tema de su misma región.
resource "aws_sns_topic" "this" {
  name = "${var.prefijo}-alertas-cloudfront"

  tags = { Name = "${var.prefijo}-alertas-cloudfront" }
}

resource "aws_sns_topic_subscription" "correo" {
  topic_arn = aws_sns_topic.this.arn
  protocol  = "email"
  endpoint  = var.correo
}

# Mismo umbral que los 5xx de la API: más del 5 % durante 5 minutos.
resource "aws_cloudwatch_metric_alarm" "errores_5xx" {
  alarm_name          = "${var.prefijo}-cloudfront-5xx"
  alarm_description   = "Más del 5 % de las solicitudes de CloudFront devolvieron 5xx durante 5 minutos"
  namespace           = "AWS/CloudFront"
  metric_name         = "5xxErrorRate"
  statistic           = "Average"
  period              = 60
  evaluation_periods  = 5
  datapoints_to_alarm = 5
  threshold           = 5
  comparison_operator = "GreaterThanThreshold"
  treat_missing_data  = "notBreaching"
  alarm_actions       = [aws_sns_topic.this.arn]

  dimensions = {
    DistributionId = var.distribucion_id
    Region         = "Global"
  }
}
