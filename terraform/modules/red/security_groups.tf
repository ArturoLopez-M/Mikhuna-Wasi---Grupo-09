# Ningún grupo abre puertos a 0.0.0.0/0: cada regla apunta a otro grupo de
# seguridad o a la prefix list del endpoint de DynamoDB.

resource "aws_security_group" "lambdas" {
  name        = "${var.prefijo}-lambdas"
  description = "Lambdas de los modulos y de Lectura y Configuracion dentro de la VPC"
  vpc_id      = aws_vpc.this.id

  tags = { Name = "${var.prefijo}-lambdas" }
}

resource "aws_security_group" "rds_proxy" {
  name        = "${var.prefijo}-rds-proxy"
  description = "RDS Proxy frente a Aurora"
  vpc_id      = aws_vpc.this.id

  tags = { Name = "${var.prefijo}-rds-proxy" }
}

resource "aws_security_group" "aurora" {
  name        = "${var.prefijo}-aurora"
  description = "Cluster Aurora PostgreSQL"
  vpc_id      = aws_vpc.this.id

  tags = { Name = "${var.prefijo}-aurora" }
}

resource "aws_security_group" "elasticache" {
  name        = "${var.prefijo}-elasticache"
  description = "ElastiCache para el control de duplicados y lecturas"
  vpc_id      = aws_vpc.this.id

  tags = { Name = "${var.prefijo}-elasticache" }
}

resource "aws_security_group" "endpoints" {
  name        = "${var.prefijo}-endpoints"
  description = "Endpoint de interfaz de EventBridge"
  vpc_id      = aws_vpc.this.id

  tags = { Name = "${var.prefijo}-endpoints" }
}

# Salidas de las Lambdas.
resource "aws_vpc_security_group_egress_rule" "lambdas_a_rds_proxy" {
  security_group_id            = aws_security_group.lambdas.id
  referenced_security_group_id = aws_security_group.rds_proxy.id
  ip_protocol                  = "tcp"
  from_port                    = 5432
  to_port                      = 5432
  description                  = "PostgreSQL hacia RDS Proxy"
}

resource "aws_vpc_security_group_egress_rule" "lambdas_a_elasticache" {
  security_group_id            = aws_security_group.lambdas.id
  referenced_security_group_id = aws_security_group.elasticache.id
  ip_protocol                  = "tcp"
  from_port                    = 6379
  to_port                      = 6379
  description                  = "Redis hacia ElastiCache"
}

resource "aws_vpc_security_group_egress_rule" "lambdas_a_endpoints" {
  security_group_id            = aws_security_group.lambdas.id
  referenced_security_group_id = aws_security_group.endpoints.id
  ip_protocol                  = "tcp"
  from_port                    = 443
  to_port                      = 443
  description                  = "HTTPS hacia el endpoint de EventBridge"
}

resource "aws_vpc_security_group_egress_rule" "lambdas_a_dynamodb" {
  security_group_id = aws_security_group.lambdas.id
  prefix_list_id    = aws_vpc_endpoint.dynamodb.prefix_list_id
  ip_protocol       = "tcp"
  from_port         = 443
  to_port           = 443
  description       = "HTTPS hacia el endpoint gateway de DynamoDB"
}

# RDS Proxy: entra desde las Lambdas y sale solo hacia Aurora.
resource "aws_vpc_security_group_ingress_rule" "rds_proxy_desde_lambdas" {
  security_group_id            = aws_security_group.rds_proxy.id
  referenced_security_group_id = aws_security_group.lambdas.id
  ip_protocol                  = "tcp"
  from_port                    = 5432
  to_port                      = 5432
  description                  = "PostgreSQL desde las Lambdas"
}

resource "aws_vpc_security_group_egress_rule" "rds_proxy_a_aurora" {
  security_group_id            = aws_security_group.rds_proxy.id
  referenced_security_group_id = aws_security_group.aurora.id
  ip_protocol                  = "tcp"
  from_port                    = 5432
  to_port                      = 5432
  description                  = "PostgreSQL hacia Aurora"
}

# Aurora solo acepta conexiones del proxy.
resource "aws_vpc_security_group_ingress_rule" "aurora_desde_rds_proxy" {
  security_group_id            = aws_security_group.aurora.id
  referenced_security_group_id = aws_security_group.rds_proxy.id
  ip_protocol                  = "tcp"
  from_port                    = 5432
  to_port                      = 5432
  description                  = "PostgreSQL desde RDS Proxy"
}

# ElastiCache solo acepta conexiones de las Lambdas.
resource "aws_vpc_security_group_ingress_rule" "elasticache_desde_lambdas" {
  security_group_id            = aws_security_group.elasticache.id
  referenced_security_group_id = aws_security_group.lambdas.id
  ip_protocol                  = "tcp"
  from_port                    = 6379
  to_port                      = 6379
  description                  = "Redis desde las Lambdas"
}

# El endpoint de EventBridge solo acepta HTTPS de las Lambdas.
resource "aws_vpc_security_group_ingress_rule" "endpoints_desde_lambdas" {
  security_group_id            = aws_security_group.endpoints.id
  referenced_security_group_id = aws_security_group.lambdas.id
  ip_protocol                  = "tcp"
  from_port                    = 443
  to_port                      = 443
  description                  = "HTTPS desde las Lambdas"
}
