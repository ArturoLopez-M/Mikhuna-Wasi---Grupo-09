data "aws_iam_policy_document" "confianza" {
  statement {
    effect  = "Allow"
    actions = ["sts:AssumeRole"]

    principals {
      type        = "Service"
      identifiers = ["rds.amazonaws.com"]
    }
  }
}

data "aws_iam_policy_document" "lee_secreto" {
  statement {
    effect    = "Allow"
    actions   = ["secretsmanager:GetSecretValue"]
    resources = [var.secret_arn]
  }
}

resource "aws_iam_role" "this" {
  name               = "${var.prefijo}-rds-proxy"
  assume_role_policy = data.aws_iam_policy_document.confianza.json
}

resource "aws_iam_role_policy" "lee_secreto" {
  name   = "lectura-secreto-aurora"
  role   = aws_iam_role.this.id
  policy = data.aws_iam_policy_document.lee_secreto.json
}

# El proxy se conecta a Aurora con el secreto; las Lambdas se conectan al proxy
# con un token de IAM (iam_auth = REQUIRED), sin contraseña.
resource "aws_db_proxy" "this" {
  name                   = "${var.prefijo}-proxy"
  engine_family          = "POSTGRESQL"
  role_arn               = aws_iam_role.this.arn
  vpc_subnet_ids         = var.subredes
  vpc_security_group_ids = [var.security_group_id]
  require_tls            = true

  auth {
    auth_scheme = "SECRETS"
    iam_auth    = "REQUIRED"
    secret_arn  = var.secret_arn
  }

  tags = { Name = "${var.prefijo}-proxy" }
}

resource "aws_db_proxy_default_target_group" "this" {
  db_proxy_name = aws_db_proxy.this.name

  connection_pool_config {
    max_connections_percent = 100
  }
}

resource "aws_db_proxy_target" "this" {
  db_proxy_name         = aws_db_proxy.this.name
  target_group_name     = aws_db_proxy_default_target_group.this.name
  db_cluster_identifier = var.cluster_id
}

# Endpoint de solo lectura, hacia la instancia de lectura de Aurora (solo prod).
resource "aws_db_proxy_endpoint" "lectura" {
  count = var.con_lector ? 1 : 0

  db_proxy_name          = aws_db_proxy.this.name
  db_proxy_endpoint_name = "${var.prefijo}-proxy-lectura"
  vpc_subnet_ids         = var.subredes
  vpc_security_group_ids = [var.security_group_id]
  target_role            = "READ_ONLY"
}
