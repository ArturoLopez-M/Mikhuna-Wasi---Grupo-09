# Lambdas de negocio dentro de la VPC: Pedidos, Cocina, Pagos y Delivery (cada
# una consume su cola SQS) y Lectura y Configuración (la invocan las APIs).
# Se conectan a Aurora solo por RDS Proxy con autenticación IAM, sin contraseña.
locals {
  modulos_con_cola = toset(["pedidos", "cocina", "pagos", "delivery"])
  codigo_raiz      = "${path.root}/../backend/dist"

  rds_db_arn = "arn:aws:rds-db:${var.region}:${var.account_id}:dbuser:${var.proxy_resource_id}/${var.db_usuario}"
  bus_arn    = "arn:aws:events:${var.region}:${var.account_id}:event-bus/${var.bus_eventos_nombre}"

  url_base = "${var.db_usuario}@%s:5432/${var.db_nombre}?sslmode=require"

  variables_comunes = {
    NODE_ENV       = "production"
    DATABASE_URL   = "postgresql://${format(local.url_base, var.proxy_endpoint)}"
    REDIS_URL      = "rediss://${var.redis_endpoint}:6379"
    EVENT_BUS_NAME = var.bus_eventos_nombre
  }

  # Solo Lectura y Configuración lee de la instancia de lectura, y solo existe en prod.
  variables_lectura = merge(
    local.variables_comunes,
    { CONNECTIONS_TABLE = var.conexiones_tabla_nombre },
    var.proxy_endpoint_lectura == null ? {} : {
      DATABASE_READ_URL = "postgresql://${format(local.url_base, var.proxy_endpoint_lectura)}"
    },
  )

  permiso_base_de_datos = {
    BaseDeDatosPorRdsProxy = {
      acciones = ["rds-db:connect"]
      recursos = [local.rds_db_arn]
    }
  }

  permiso_eventos = {
    PublicarEventosDeNegocio = {
      acciones = ["events:PutEvents"]
      recursos = [local.bus_arn]
    }
  }
}

module "modulo" {
  source   = "../lambda_funcion"
  for_each = local.modulos_con_cola

  prefijo          = var.prefijo
  nombre           = each.key
  codigo_dir       = "${local.codigo_raiz}/${each.key}"
  memoria_mb       = 512
  timeout_segundos = 10

  log_group_arn    = var.log_group_arns["/aws/lambda/${var.prefijo}-${each.key}"]
  log_group_nombre = "/aws/lambda/${var.prefijo}-${each.key}"

  en_vpc             = true
  subredes           = var.subredes
  security_group_ids = [var.security_group_id]

  variables_entorno = local.variables_comunes

  permisos = merge(
    local.permiso_base_de_datos,
    local.permiso_eventos,
    {
      ConsumirSuCola = {
        acciones = ["sqs:ReceiveMessage", "sqs:DeleteMessage", "sqs:GetQueueAttributes"]
        recursos = [var.colas[each.key].arn]
      }
    },
  )
}

resource "aws_lambda_event_source_mapping" "cola" {
  for_each = local.modulos_con_cola

  event_source_arn        = var.colas[each.key].arn
  function_name           = module.modulo[each.key].function_arn
  batch_size              = 10
  function_response_types = ["ReportBatchItemFailures"]
}

module "lectura_config" {
  source = "../lambda_funcion"

  prefijo          = var.prefijo
  nombre           = "lectura-config"
  codigo_dir       = "${local.codigo_raiz}/lectura-config"
  memoria_mb       = 512
  timeout_segundos = 10

  log_group_arn    = var.log_group_arns["/aws/lambda/${var.prefijo}-lectura-config"]
  log_group_nombre = "/aws/lambda/${var.prefijo}-lectura-config"

  en_vpc             = true
  subredes           = var.subredes
  security_group_ids = [var.security_group_id]

  variables_entorno = local.variables_lectura

  permisos = merge(
    local.permiso_base_de_datos,
    local.permiso_eventos,
    {
      RegistrarConexionesWebSocket = {
        acciones = ["dynamodb:PutItem", "dynamodb:DeleteItem"]
        recursos = [var.conexiones_tabla_arn]
      }
    },
  )
}
