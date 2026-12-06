resource "aws_db_subnet_group" "this" {
  name       = "${var.prefijo}-aurora"
  subnet_ids = var.subredes

  tags = { Name = "${var.prefijo}-aurora" }
}

# Todo es destruible: sin protección contra borrado y sin snapshot final.
resource "aws_rds_cluster" "this" {
  cluster_identifier = "${var.prefijo}-aurora"
  engine             = "aurora-postgresql"
  engine_mode        = "provisioned"
  engine_version     = var.version_motor
  database_name      = var.nombre_base

  master_username = var.usuario
  master_password = var.password

  db_subnet_group_name   = aws_db_subnet_group.this.name
  vpc_security_group_ids = [var.security_group_id]

  storage_encrypted    = true
  enable_http_endpoint = true

  deletion_protection = false
  skip_final_snapshot = true

  serverlessv2_scaling_configuration {
    min_capacity = var.acu_min
    max_capacity = var.acu_max
  }

  tags = { Name = "${var.prefijo}-aurora" }
}

resource "aws_rds_cluster_instance" "escritor" {
  identifier         = "${var.prefijo}-aurora-escritor"
  cluster_identifier = aws_rds_cluster.this.id
  engine             = aws_rds_cluster.this.engine
  engine_version     = aws_rds_cluster.this.engine_version
  instance_class     = "db.serverless"
  promotion_tier     = 0
}

# Instancia de lectura en otra zona: solo en prod. Se promueve si falla la de escritura.
resource "aws_rds_cluster_instance" "lector" {
  count = var.con_lector ? 1 : 0

  identifier         = "${var.prefijo}-aurora-lector"
  cluster_identifier = aws_rds_cluster.this.id
  engine             = aws_rds_cluster.this.engine
  engine_version     = aws_rds_cluster.this.engine_version
  instance_class     = "db.serverless"
  promotion_tier     = 1

  depends_on = [aws_rds_cluster_instance.escritor]
}
