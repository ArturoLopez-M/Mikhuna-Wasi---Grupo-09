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
