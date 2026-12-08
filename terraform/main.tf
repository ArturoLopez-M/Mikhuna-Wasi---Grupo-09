locals {
  prefijo = "mikhuna-${var.ambiente}"

  log_group_flow_logs = "/aws/vpc/${local.prefijo}/flow-logs"

  funciones_lambda_vpc = ["pedidos", "cocina", "pagos", "delivery", "lectura-config"]
  # El Autorizador WebSocket va fuera de la VPC, pero su log group se crea igual.
  funciones_lambda_fuera_vpc = ["autorizador-ws", "notificaciones"]
  log_groups_lambdas         = [for n in concat(local.funciones_lambda_vpc, local.funciones_lambda_fuera_vpc) : "/aws/lambda/${local.prefijo}-${n}"]

  # El bus lo crea la capa de notificaciones con este mismo nombre.
  bus_eventos_nombre = "${local.prefijo}-eventos"
}

module "logs" {
  source = "./modules/logs"

  prefijo    = local.prefijo
  account_id = var.account_id
  log_groups = toset(concat([local.log_group_flow_logs], local.log_groups_lambdas))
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
  correo  = var.correo_alertas
}

module "colas" {
  source = "./modules/colas"

  prefijo       = local.prefijo
  sns_topic_arn = module.alertas.topic_arn
}

module "lambdas_negocio" {
  source = "./modules/lambdas_negocio"

  prefijo    = local.prefijo
  region     = var.region
  account_id = var.account_id

  subredes          = module.red.subredes_privadas
  security_group_id = module.red.security_groups.lambdas
  colas             = module.colas.colas
  log_group_arns    = module.logs.log_group_arns

  proxy_endpoint         = module.rds_proxy.endpoint
  proxy_endpoint_lectura = module.rds_proxy.endpoint_lectura
  proxy_resource_id      = module.rds_proxy.proxy_resource_id
  db_usuario             = module.secretos.usuario
  db_nombre              = module.aurora.nombre_base
  redis_endpoint         = module.elasticache.endpoint_principal

  bus_eventos_nombre      = local.bus_eventos_nombre
  conexiones_tabla_nombre = module.conexiones.tabla_nombre
  conexiones_tabla_arn    = module.conexiones.tabla_arn
}

module "cognito" {
  source = "./modules/cognito"

  prefijo = local.prefijo
}

# Fuera de la VPC: necesita salir a internet para bajar las llaves de Cognito.
module "autorizador_ws" {
  source = "./modules/lambda_funcion"

  prefijo          = local.prefijo
  nombre           = "autorizador-ws"
  codigo_dir       = "${path.root}/../backend/dist/autorizador-ws"
  memoria_mb       = 128
  timeout_segundos = 5

  log_group_arn    = module.logs.log_group_arns["/aws/lambda/${local.prefijo}-autorizador-ws"]
  log_group_nombre = "/aws/lambda/${local.prefijo}-autorizador-ws"

  variables_entorno = {
    NODE_ENV             = "production"
    COGNITO_USER_POOL_ID = module.cognito.user_pool_id
    COGNITO_CLIENT_ID    = module.cognito.client_id
  }
}

module "api_rest" {
  source = "./modules/api_rest"

  prefijo    = local.prefijo
  etapa      = var.ambiente
  region     = var.region
  account_id = var.account_id

  user_pool_arn         = module.cognito.user_pool_arn
  colas                 = module.colas.colas
  lectura_invoke_arn    = module.lambdas_negocio.funciones["lectura-config"].invoke_arn
  lectura_function_name = module.lambdas_negocio.funciones["lectura-config"].nombre

  limite_por_segundo = var.api_limite_por_segundo
  limite_rafaga      = var.api_limite_rafaga
}

module "api_websocket" {
  source = "./modules/api_websocket"

  prefijo = local.prefijo
  etapa   = var.ambiente

  lectura_invoke_arn        = module.lambdas_negocio.funciones["lectura-config"].invoke_arn
  lectura_function_name     = module.lambdas_negocio.funciones["lectura-config"].nombre
  autorizador_invoke_arn    = module.autorizador_ws.invoke_arn
  autorizador_function_name = module.autorizador_ws.function_name

  limite_por_segundo = var.api_limite_por_segundo
  limite_rafaga      = var.api_limite_rafaga
}

module "eventos" {
  source = "./modules/eventos"

  prefijo    = local.prefijo
  bus_nombre = local.bus_eventos_nombre
  etapa      = var.ambiente

  conexiones_tabla_nombre  = module.conexiones.tabla_nombre
  conexiones_tabla_arn     = module.conexiones.tabla_arn
  websocket_endpoint_https = module.api_websocket.endpoint_https
  websocket_execution_arn  = module.api_websocket.execution_arn

  log_group_arn    = module.logs.log_group_arns["/aws/lambda/${local.prefijo}-notificaciones"]
  log_group_nombre = "/aws/lambda/${local.prefijo}-notificaciones"
  sns_topic_arn    = module.alertas.topic_arn
}

module "web_bucket" {
  source = "./modules/bucket"

  nombre = "${local.prefijo}-frontend-${var.account_id}"
}

# El log group del WAF va en us-east-1 y su nombre debe empezar con aws-waf-logs-.
module "logs_waf" {
  source    = "./modules/logs"
  providers = { aws = aws.us_east_1 }

  prefijo    = "${local.prefijo}-waf"
  account_id = var.account_id
  log_groups = toset(["aws-waf-logs-${local.prefijo}"])
}

module "waf" {
  source    = "./modules/waf"
  providers = { aws = aws.us_east_1 }

  prefijo       = local.prefijo
  log_group_arn = module.logs_waf.log_group_arns["aws-waf-logs-${local.prefijo}"]
}

# Solo con dominio propio; sin él se usa el certificado por defecto de CloudFront.
module "certificado" {
  source    = "./modules/certificado"
  providers = { aws = aws.us_east_1 }
  count     = var.dominio == "" ? 0 : 1

  dominio = var.dominio
}

module "cloudfront" {
  source = "./modules/cloudfront"

  prefijo = local.prefijo
  etapa   = var.ambiente

  bucket_id               = module.web_bucket.id
  bucket_arn              = module.web_bucket.arn
  bucket_dominio_regional = module.web_bucket.regional_domain_name
  api_rest_dominio        = module.api_rest.dominio
  api_websocket_dominio   = module.api_websocket.dominio
  web_acl_arn             = module.waf.web_acl_arn
  clase_de_precio         = var.cloudfront_clase_de_precio
  dominio                 = var.dominio
  certificado_arn         = one(module.certificado[*].certificado_arn)
}

module "respaldos" {
  source = "./modules/respaldos"

  prefijo            = local.prefijo
  aurora_cluster_arn = module.aurora.cluster_arn
  sns_topic_arn      = module.alertas.topic_arn

  respaldo_completo     = var.respaldo_completo
  retencion_diaria_dias = var.respaldo_retencion_diaria_dias
  # En prod nunca se borra la bóveda con respaldos a la fuerza.
  force_destroy = var.ambiente != "prod"
}

module "alarmas" {
  source = "./modules/alarmas"

  prefijo       = local.prefijo
  sns_topic_arn = module.alertas.topic_arn

  api_nombre                   = "${local.prefijo}-rest"
  etapa                        = var.ambiente
  aurora_cluster_id            = module.aurora.cluster_id
  notificaciones_function_name = module.eventos.notificaciones_function_name
}

module "alarmas_cloudfront" {
  source    = "./modules/alarmas_cloudfront"
  providers = { aws = aws.us_east_1 }

  prefijo         = local.prefijo
  distribucion_id = module.cloudfront.distribucion_id
  correo          = var.correo_alertas
}
