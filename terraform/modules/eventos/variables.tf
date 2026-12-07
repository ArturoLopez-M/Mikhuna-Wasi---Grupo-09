variable "prefijo" {
  description = "Prefijo de nombres del ambiente, por ejemplo mikhuna-dev"
  type        = string
}

variable "bus_nombre" {
  description = "Nombre del bus; debe coincidir con el que usan los permisos de las Lambdas de negocio"
  type        = string
}

variable "etapa" {
  description = "Nombre de la etapa del WebSocket"
  type        = string
}

variable "fuente_eventos" {
  description = "Valor de Source con el que los módulos publican sus eventos"
  type        = string
  default     = "mikhuna-wasi"
}

variable "tipos_evento" {
  description = "Tipos de evento (detail-type) que la regla entrega a Notificaciones"
  type        = list(string)
  default = [
    "order.created",
    "order.preparing",
    "order.ready",
    "order.paid",
    "order.cancelled",
    "delivery.updated",
    "config.updated",
    "write.result",
  ]
}

variable "conexiones_tabla_nombre" {
  description = "Nombre de la tabla Conexiones de DynamoDB"
  type        = string
}

variable "conexiones_tabla_arn" {
  description = "ARN de la tabla Conexiones de DynamoDB"
  type        = string
}

variable "websocket_endpoint_https" {
  description = "URL https de la etapa de la API WebSocket"
  type        = string
}

variable "websocket_execution_arn" {
  description = "ARN de ejecución de la API WebSocket"
  type        = string
}

variable "log_group_arn" {
  description = "ARN del log group de la Lambda de Notificaciones"
  type        = string
}

variable "log_group_nombre" {
  description = "Nombre del log group de la Lambda de Notificaciones"
  type        = string
}

variable "sns_topic_arn" {
  description = "Tema SNS al que avisa la alarma de la DLQ"
  type        = string
}

variable "retencion_dlq_segundos" {
  description = "Tiempo que la DLQ conserva los eventos para revisarlos, en segundos"
  type        = number
  default     = 1209600
}
