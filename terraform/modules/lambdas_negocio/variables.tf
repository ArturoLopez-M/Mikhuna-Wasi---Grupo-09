variable "prefijo" {
  description = "Prefijo de nombres del ambiente, por ejemplo mikhuna-dev"
  type        = string
}

variable "region" {
  description = "Región de AWS, para construir los ARN de permisos"
  type        = string
}

variable "account_id" {
  description = "ID de la cuenta de AWS, para construir los ARN de permisos"
  type        = string
}

variable "subredes" {
  description = "Subredes privadas de la VPC"
  type        = list(string)
}

variable "security_group_id" {
  description = "Security group de las Lambdas, creado en la capa de red"
  type        = string
}

variable "colas" {
  description = "Cola de cada módulo, con su ARN"
  type        = map(object({ arn = string }))
}

variable "log_group_arns" {
  description = "ARN de los log groups, por nombre completo"
  type        = map(string)
}

variable "proxy_endpoint" {
  description = "Endpoint de RDS Proxy"
  type        = string
}

variable "proxy_endpoint_lectura" {
  description = "Endpoint de solo lectura de RDS Proxy; nulo en dev y qa"
  type        = string
  default     = null
}

variable "proxy_resource_id" {
  description = "Identificador prx-... del proxy, para el permiso rds-db:connect"
  type        = string
}

variable "db_usuario" {
  description = "Usuario de la base con el que se firma el token IAM"
  type        = string
}

variable "db_nombre" {
  description = "Nombre de la base de datos"
  type        = string
}

variable "redis_endpoint" {
  description = "Endpoint principal de ElastiCache"
  type        = string
}

variable "bus_eventos_nombre" {
  description = "Nombre del bus de EventBridge donde se publican los eventos de negocio"
  type        = string
}

variable "conexiones_tabla_nombre" {
  description = "Nombre de la tabla Conexiones de DynamoDB"
  type        = string
}

variable "conexiones_tabla_arn" {
  description = "ARN de la tabla Conexiones de DynamoDB"
  type        = string
}
