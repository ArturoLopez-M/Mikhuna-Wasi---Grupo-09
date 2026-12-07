# AWS Backup de Aurora. Los respaldos corren entre la 1:00 y las 9:00 a. m. (hora de
# Perú, UTC-5), o sea entre las 06:00 y las 14:00 UTC, que es la zona horaria de AWS
# Backup. Con respaldo completo hay copia diaria, semanal y continua; sin él, solo la diaria.
locals {
  # Inicia a la 1:00 a. m. y termina como máximo a las 9:00 a. m. (60 + 420 minutos).
  ventana_inicio_min   = 60
  ventana_duracion_min = 420
}

resource "aws_backup_vault" "this" {
  name          = "${var.prefijo}-respaldos"
  force_destroy = var.force_destroy

  tags = { Name = "${var.prefijo}-respaldos" }
}

resource "aws_backup_plan" "this" {
  name = "${var.prefijo}-aurora"

  rule {
    rule_name         = "diario"
    target_vault_name = aws_backup_vault.this.name
    schedule          = "cron(0 6 * * ? *)"
    start_window      = local.ventana_inicio_min
    completion_window = local.ventana_duracion_min

    lifecycle {
      delete_after = var.retencion_diaria_dias
    }
  }

  dynamic "rule" {
    for_each = var.respaldo_completo ? [1] : []

    content {
      rule_name         = "semanal"
      target_vault_name = aws_backup_vault.this.name
      schedule          = "cron(0 7 ? * SUN *)"
      start_window      = local.ventana_inicio_min
      completion_window = local.ventana_duracion_min

      lifecycle {
        delete_after = var.retencion_semanal_dias
      }
    }
  }

  # Recuperación a un punto en el tiempo.
  dynamic "rule" {
    for_each = var.respaldo_completo ? [1] : []

    content {
      rule_name                = "continuo"
      target_vault_name        = aws_backup_vault.this.name
      schedule                 = "cron(0 6 * * ? *)"
      enable_continuous_backup = true

      lifecycle {
        delete_after = var.retencion_continua_dias
      }
    }
  }

  tags = { Name = "${var.prefijo}-aurora" }
}

data "aws_iam_policy_document" "asumir" {
  statement {
    actions = ["sts:AssumeRole"]

    principals {
      type        = "Service"
      identifiers = ["backup.amazonaws.com"]
    }
  }
}

resource "aws_iam_role" "this" {
  name               = "${var.prefijo}-backup"
  assume_role_policy = data.aws_iam_policy_document.asumir.json
}

resource "aws_iam_role_policy_attachment" "respaldo" {
  role       = aws_iam_role.this.name
  policy_arn = "arn:aws:iam::aws:policy/service-role/AWSBackupServiceRolePolicyForBackup"
}

resource "aws_iam_role_policy_attachment" "restauracion" {
  role       = aws_iam_role.this.name
  policy_arn = "arn:aws:iam::aws:policy/service-role/AWSBackupServiceRolePolicyForRestores"
}

resource "aws_backup_selection" "aurora" {
  name         = "${var.prefijo}-aurora"
  plan_id      = aws_backup_plan.this.id
  iam_role_arn = aws_iam_role.this.arn
  resources    = [var.aurora_cluster_arn]
}

# Un respaldo fallido avisa al equipo por SNS.
resource "aws_cloudwatch_metric_alarm" "respaldo_fallido" {
  alarm_name          = "${var.prefijo}-respaldo-fallido"
  alarm_description   = "Falló un trabajo de respaldo de AWS Backup"
  namespace           = "AWS/Backup"
  metric_name         = "NumberOfBackupJobsFailed"
  statistic           = "Sum"
  period              = 300
  evaluation_periods  = 1
  threshold           = 0
  comparison_operator = "GreaterThanThreshold"
  treat_missing_data  = "notBreaching"
  alarm_actions       = [var.sns_topic_arn]
}
