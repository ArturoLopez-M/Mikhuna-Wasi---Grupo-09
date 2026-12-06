locals {
  prefijo = "mikhuna-${var.ambiente}"

  log_group_flow_logs = "/aws/vpc/${local.prefijo}/flow-logs"
}

module "logs" {
  source = "./modules/logs"

  prefijo    = local.prefijo
  account_id = var.account_id
  log_groups = [local.log_group_flow_logs]
}

module "red" {
  source = "./modules/red"

  prefijo  = local.prefijo
  vpc_cidr = var.vpc_cidr
  zonas    = var.zonas

  flow_logs_log_group_arn = module.logs.log_group_arns[local.log_group_flow_logs]
}

module "secretos" {
  source = "./modules/secretos"

  prefijo = local.prefijo
}

module "aurora" {
  source = "./modules/aurora"

  prefijo           = local.prefijo
  subredes          = module.red.subredes_privadas
  security_group_id = module.red.security_groups.aurora
  usuario           = module.secretos.usuario
  password          = module.secretos.password
  acu_min           = var.aurora_acu_min
  acu_max           = var.aurora_acu_max
  con_lector        = var.aurora_con_lector
}

module "elasticache" {
  source = "./modules/elasticache"

  prefijo           = local.prefijo
  subredes          = module.red.subredes_privadas
  security_group_id = module.red.security_groups.elasticache
  tipo_nodo         = var.elasticache_tipo_nodo
  con_replica       = var.elasticache_con_replica
}

module "rds_proxy" {
  source = "./modules/rds_proxy"

  prefijo           = local.prefijo
  subredes          = module.red.subredes_privadas
  security_group_id = module.red.security_groups.rds_proxy
  secret_arn        = module.secretos.secret_arn
  cluster_id        = module.aurora.cluster_id
  con_lector        = var.aurora_con_lector
}

module "conexiones" {
  source = "./modules/conexiones"

  prefijo = local.prefijo
}

module "alertas" {
  source = "./modules/alertas"

  prefijo = local.prefijo
}

module "colas" {
  source = "./modules/colas"

  prefijo       = local.prefijo
  sns_topic_arn = module.alertas.topic_arn
}
