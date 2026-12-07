output "vpc_id" {
  description = "ID de la VPC del ambiente"
  value       = module.red.vpc_id
}

output "subredes_privadas" {
  description = "IDs de las subredes privadas"
  value       = module.red.subredes_privadas
}

output "security_groups" {
  description = "IDs de los grupos de seguridad, por función"
  value       = module.red.security_groups
}

output "aurora_endpoint_escritura" {
  description = "Endpoint de escritura de Aurora"
  value       = module.aurora.endpoint_escritura
}

output "rds_proxy_endpoint" {
  description = "Endpoint de RDS Proxy"
  value       = module.rds_proxy.endpoint
}

output "rds_proxy_endpoint_lectura" {
  description = "Endpoint de solo lectura de RDS Proxy; vacío en dev y qa"
  value       = module.rds_proxy.endpoint_lectura
}

output "elasticache_endpoint" {
  description = "Endpoint principal de ElastiCache"
  value       = module.elasticache.endpoint_principal
}

output "tabla_conexiones" {
  description = "Nombre de la tabla Conexiones de DynamoDB"
  value       = module.conexiones.tabla_nombre
}

output "secreto_aurora_arn" {
  description = "ARN del secreto con la credencial de Aurora"
  value       = module.secretos.secret_arn
}

output "colas" {
  description = "URL, ARN y nombre de la cola de cada módulo"
  value       = module.colas.colas
}

output "dlqs" {
  description = "URL, ARN y nombre de la DLQ de cada módulo"
  value       = module.colas.dlqs
}

output "sns_alertas_arn" {
  description = "ARN del tema SNS de alertas del equipo técnico"
  value       = module.alertas.topic_arn
}

output "lambdas_negocio" {
  description = "Nombre, ARN y ARN de invocación de cada Lambda de negocio"
  value       = module.lambdas_negocio.funciones
}

output "cognito_user_pool_id" {
  description = "ID del User Pool de Cognito"
  value       = module.cognito.user_pool_id
}

output "cognito_client_id" {
  description = "ID del cliente web de Cognito"
  value       = module.cognito.client_id
}

output "api_rest_url" {
  description = "URL base de la etapa de la API REST"
  value       = module.api_rest.url
}

output "websocket_url" {
  description = "URL wss a la que se conectan las pantallas"
  value       = module.api_websocket.endpoint_wss
}

output "websocket_endpoint_https" {
  description = "URL https de la etapa WebSocket, para la Lambda de Notificaciones"
  value       = module.api_websocket.endpoint_https
}

output "bus_eventos_nombre" {
  description = "Nombre del bus de EventBridge"
  value       = module.eventos.bus_nombre
}

output "dlq_eventos_url" {
  description = "URL de la DLQ de eventos"
  value       = module.eventos.dlq_url
}

output "cloudfront_dominio" {
  description = "Dominio de CloudFront, entrada única de la web, la API y el WebSocket"
  value       = module.cloudfront.dominio
}

output "cloudfront_distribucion_id" {
  description = "ID de la distribución, para invalidar la caché al publicar la web"
  value       = module.cloudfront.distribucion_id
}

output "web_bucket" {
  description = "Bucket donde se publica frontend/dist"
  value       = module.web_bucket.id
}

output "frontend_ws_url" {
  description = "Valor de VITE_WS_URL para compilar el frontend"
  value       = "wss://${module.cloudfront.dominio}/${var.ambiente}"
}

output "certificado_validacion_dns" {
  description = "Registros DNS para validar el certificado; vacío sin dominio propio"
  value       = one(module.certificado[*].validacion_dns)
}

output "respaldos_vault" {
  description = "Bóveda de AWS Backup con los respaldos de Aurora"
  value       = module.respaldos.vault_name
}
