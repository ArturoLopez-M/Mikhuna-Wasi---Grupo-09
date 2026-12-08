# Una función Lambda con su propio rol. El rol solo recibe los permisos que se
# le pasan en `permisos`, más escribir en su log group y, si va en la VPC, crear
# y borrar sus interfaces de red.
data "archive_file" "codigo" {
  type        = "zip"
  source_dir  = var.codigo_dir
  output_path = "${path.root}/.terraform/zips/${var.prefijo}-${var.nombre}.zip"
}

data "aws_iam_policy_document" "confianza" {
  statement {
    effect  = "Allow"
    actions = ["sts:AssumeRole"]

    principals {
      type        = "Service"
      identifiers = ["lambda.amazonaws.com"]
    }
  }
}

data "aws_iam_policy_document" "permisos" {
  statement {
    sid       = "EscribirLogs"
    effect    = "Allow"
    actions   = ["logs:CreateLogStream", "logs:PutLogEvents"]
    resources = [var.log_group_arn, "${var.log_group_arn}:*"]
  }

  # Estas acciones de red no admiten restringir el recurso.
  dynamic "statement" {
    for_each = var.en_vpc ? [1] : []

    content {
      sid    = "InterfacesDeRedDeLaVpc"
      effect = "Allow"
      actions = [
        "ec2:CreateNetworkInterface",
        "ec2:DescribeNetworkInterfaces",
        "ec2:DeleteNetworkInterface"
      ]
      resources = ["*"]
    }
  }

  dynamic "statement" {
    for_each = var.permisos

    content {
      sid       = statement.key
      effect    = "Allow"
      actions   = statement.value.acciones
      resources = statement.value.recursos
    }
  }
}

resource "aws_iam_role" "this" {
  name               = "${var.prefijo}-${var.nombre}"
  assume_role_policy = data.aws_iam_policy_document.confianza.json
}

resource "aws_iam_role_policy" "this" {
  name   = "permisos"
  role   = aws_iam_role.this.id
  policy = data.aws_iam_policy_document.permisos.json
}

resource "aws_lambda_function" "this" {
  function_name = "${var.prefijo}-${var.nombre}"
  role          = aws_iam_role.this.arn
  runtime       = var.runtime
  handler       = "index.handler"
  architectures = ["x86_64"]
  memory_size   = var.memoria_mb
  timeout       = var.timeout_segundos

  filename         = data.archive_file.codigo.output_path
  source_code_hash = data.archive_file.codigo.output_base64sha256

  logging_config {
    log_format = "Text"
    log_group  = var.log_group_nombre
  }

  dynamic "vpc_config" {
    for_each = var.en_vpc ? [1] : []

    content {
      subnet_ids         = var.subredes
      security_group_ids = var.security_group_ids
    }
  }

  environment {
    variables = var.variables_entorno
  }

  depends_on = [aws_iam_role_policy.this]
}
