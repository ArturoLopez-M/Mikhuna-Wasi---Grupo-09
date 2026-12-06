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
