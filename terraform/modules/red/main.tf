data "aws_region" "current" {}

# VPC sin Internet Gateway ni NAT: los recursos se comunican solo por red interna
# y salen a servicios de AWS únicamente por los endpoints de DynamoDB y EventBridge.
resource "aws_vpc" "this" {
  cidr_block           = var.vpc_cidr
  enable_dns_support   = true
  enable_dns_hostnames = true

  tags = { Name = "${var.prefijo}-vpc" }
}

resource "aws_subnet" "privada" {
  count = length(var.zonas)

  vpc_id            = aws_vpc.this.id
  cidr_block        = cidrsubnet(var.vpc_cidr, 4, count.index)
  availability_zone = var.zonas[count.index]

  tags = { Name = "${var.prefijo}-privada-${var.zonas[count.index]}" }
}

# Tabla de rutas privada: solo la ruta local y la del endpoint gateway de DynamoDB.
resource "aws_route_table" "privada" {
  vpc_id = aws_vpc.this.id

  tags = { Name = "${var.prefijo}-privada" }
}

resource "aws_route_table_association" "privada" {
  count = length(aws_subnet.privada)

  subnet_id      = aws_subnet.privada[count.index].id
  route_table_id = aws_route_table.privada.id
}

# El security group por defecto queda sin reglas para que nada lo use por descuido.
resource "aws_default_security_group" "this" {
  vpc_id = aws_vpc.this.id

  tags = { Name = "${var.prefijo}-default-sin-reglas" }
}

resource "aws_vpc_endpoint" "dynamodb" {
  vpc_id            = aws_vpc.this.id
  service_name      = "com.amazonaws.${data.aws_region.current.name}.dynamodb"
  vpc_endpoint_type = "Gateway"
  route_table_ids   = [aws_route_table.privada.id]

  tags = { Name = "${var.prefijo}-dynamodb" }
}

resource "aws_vpc_endpoint" "eventbridge" {
  vpc_id              = aws_vpc.this.id
  service_name        = "com.amazonaws.${data.aws_region.current.name}.events"
  vpc_endpoint_type   = "Interface"
  private_dns_enabled = true
  subnet_ids          = aws_subnet.privada[*].id
  security_group_ids  = [aws_security_group.endpoints.id]

  tags = { Name = "${var.prefijo}-eventbridge" }
}

# Flow logs de la VPC hacia CloudWatch Logs. El log group, su clave KMS y la
# retención vienen del módulo logs; el rol solo puede escribir en ese grupo.
data "aws_iam_policy_document" "flow_logs_confianza" {
  statement {
    effect  = "Allow"
    actions = ["sts:AssumeRole"]

    principals {
      type        = "Service"
      identifiers = ["vpc-flow-logs.amazonaws.com"]
    }
  }
}

data "aws_iam_policy_document" "flow_logs_escritura" {
  statement {
    effect = "Allow"
    actions = [
      "logs:CreateLogStream",
      "logs:PutLogEvents",
      "logs:DescribeLogStreams"
    ]
    resources = [
      var.flow_logs_log_group_arn,
      "${var.flow_logs_log_group_arn}:*"
    ]
  }
}

resource "aws_iam_role" "flow_logs" {
  name               = "${var.prefijo}-vpc-flow-logs"
  assume_role_policy = data.aws_iam_policy_document.flow_logs_confianza.json
}

resource "aws_iam_role_policy" "flow_logs" {
  name   = "escritura-flow-logs"
  role   = aws_iam_role.flow_logs.id
  policy = data.aws_iam_policy_document.flow_logs_escritura.json
}

resource "aws_flow_log" "this" {
  vpc_id               = aws_vpc.this.id
  traffic_type         = "ALL"
  log_destination_type = "cloud-watch-logs"
  log_destination      = var.flow_logs_log_group_arn
  iam_role_arn         = aws_iam_role.flow_logs.arn

  tags = { Name = "${var.prefijo}-flow-logs" }
}
