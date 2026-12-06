locals {
  prefijo = "mikhuna-${var.ambiente}"
}

module "red" {
  source = "./modules/red"

  prefijo  = local.prefijo
  vpc_cidr = var.vpc_cidr
  zonas    = var.zonas
}
