resource "aws_elasticache_subnet_group" "this" {
  name       = "${var.prefijo}-elasticache"
  subnet_ids = var.subredes
}

# Con réplica (prod): dos nodos en zonas distintas y conmutación automática.
# Sin réplica (dev y qa): un solo nodo.
resource "aws_elasticache_replication_group" "this" {
  replication_group_id = "${var.prefijo}-cache"
  description          = "Control de duplicados y consultas frecuentes de ${var.prefijo}"

  engine               = "redis"
  engine_version       = var.version_motor
  node_type            = var.tipo_nodo
  port                 = 6379
  parameter_group_name = "default.redis7"

  num_cache_clusters         = var.con_replica ? 2 : 1
  automatic_failover_enabled = var.con_replica
  multi_az_enabled           = var.con_replica

  subnet_group_name  = aws_elasticache_subnet_group.this.name
  security_group_ids = [var.security_group_id]

  at_rest_encryption_enabled = true
  transit_encryption_enabled = true

  tags = { Name = "${var.prefijo}-cache" }
}
