# Alarmas de CloudWatch del equipo técnico. Todas publican en el tema SNS de alertas.
# Las condiciones de 5 minutos son 5 periodos de 60 s consecutivos. Las alarmas de
# las DLQ y la del respaldo fallido viven en los módulos de esos recursos.

# Más del 5 % de las solicitudes con error 5xx. Con menos de 20 solicitudes por minuto
# el porcentaje no es representativo y no se evalúa.
resource "aws_cloudwatch_metric_alarm" "api_5xx" {
  alarm_name          = "${var.prefijo}-api-5xx"
  alarm_description   = "Más del 5 % de las solicitudes de la API devolvieron 5xx durante 5 minutos"
  comparison_operator = "GreaterThanThreshold"
  threshold           = 5
  evaluation_periods  = 5
  datapoints_to_alarm = 5
  treat_missing_data  = "notBreaching"
  alarm_actions       = [var.sns_topic_arn]

  metric_query {
    id          = "porcentaje"
    expression  = "IF(FILL(total, 0) >= 20, 100 * FILL(errores, 0) / FILL(total, 0), 0)"
    label       = "Porcentaje de errores 5xx"
    return_data = true
  }

  metric_query {
    id = "errores"

    metric {
      namespace   = "AWS/ApiGateway"
      metric_name = "5XXError"
      period      = 60
      stat        = "Sum"

      dimensions = {
        ApiName = var.api_nombre
        Stage   = var.etapa
      }
    }
  }

  metric_query {
    id = "total"

    metric {
      namespace   = "AWS/ApiGateway"
      metric_name = "Count"
      period      = 60
      stat        = "Sum"

      dimensions = {
        ApiName = var.api_nombre
        Stage   = var.etapa
      }
    }
  }
}

# El p95 por encima de 500 ms equivale a que más del 5 % de las operaciones lo superen.
resource "aws_cloudwatch_metric_alarm" "api_latencia" {
  alarm_name          = "${var.prefijo}-api-latencia"
  alarm_description   = "Más del 5 % de las operaciones de la API superaron 500 ms durante 5 minutos"
  namespace           = "AWS/ApiGateway"
  metric_name         = "Latency"
  extended_statistic  = "p95"
  period              = 60
  evaluation_periods  = 5
  datapoints_to_alarm = 5
  threshold           = 500
  comparison_operator = "GreaterThanThreshold"
  treat_missing_data  = "notBreaching"
  alarm_actions       = [var.sns_topic_arn]

  dimensions = {
    ApiName = var.api_nombre
    Stage   = var.etapa
  }
}

resource "aws_cloudwatch_metric_alarm" "aurora_cpu" {
  alarm_name          = "${var.prefijo}-aurora-cpu"
  alarm_description   = "La CPU de Aurora superó el 80 % durante 5 minutos"
  namespace           = "AWS/RDS"
  metric_name         = "CPUUtilization"
  statistic           = "Average"
  period              = 60
  evaluation_periods  = 5
  datapoints_to_alarm = 5
  threshold           = 80
  comparison_operator = "GreaterThanThreshold"
  treat_missing_data  = "notBreaching"
  alarm_actions       = [var.sns_topic_arn]

  dimensions = {
    DBClusterIdentifier = var.aurora_cluster_id
  }
}

resource "aws_cloudwatch_metric_alarm" "notificaciones_errores" {
  alarm_name          = "${var.prefijo}-notificaciones-errores"
  alarm_description   = "La Lambda de Notificaciones terminó con error"
  namespace           = "AWS/Lambda"
  metric_name         = "Errors"
  statistic           = "Sum"
  period              = 60
  evaluation_periods  = 1
  threshold           = 0
  comparison_operator = "GreaterThanThreshold"
  treat_missing_data  = "notBreaching"
  alarm_actions       = [var.sns_topic_arn]

  dimensions = {
    FunctionName = var.notificaciones_function_name
  }
}

# Aproxima el límite de 2 s de las notificaciones con la duración de la función.
resource "aws_cloudwatch_metric_alarm" "notificaciones_duracion" {
  alarm_name          = "${var.prefijo}-notificaciones-lentas"
  alarm_description   = "Más del 5 % de las notificaciones superaron 2 segundos durante 5 minutos"
  namespace           = "AWS/Lambda"
  metric_name         = "Duration"
  extended_statistic  = "p95"
  period              = 60
  evaluation_periods  = 5
  datapoints_to_alarm = 5
  threshold           = 2000
  comparison_operator = "GreaterThanThreshold"
  treat_missing_data  = "notBreaching"
  alarm_actions       = [var.sns_topic_arn]

  dimensions = {
    FunctionName = var.notificaciones_function_name
  }
}
