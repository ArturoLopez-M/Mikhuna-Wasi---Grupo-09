# Credencial del usuario administrador de Aurora. La usa RDS Proxy para abrir
# conexiones a la base; las Lambdas no la leen, se autentican con IAM contra el proxy.
resource "random_password" "aurora" {
  length  = 32
  special = false
}

resource "aws_secretsmanager_secret" "aurora" {
  name                    = "${var.prefijo}-aurora"
  description             = "Credencial de Aurora PostgreSQL para RDS Proxy"
  recovery_window_in_days = 0
}

resource "aws_secretsmanager_secret_version" "aurora" {
  secret_id = aws_secretsmanager_secret.aurora.id

  secret_string = jsonencode({
    username = var.usuario
    password = random_password.aurora.result
  })
}
