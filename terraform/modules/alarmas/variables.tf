variable "prefijo" {
  description = "Prefijo de nombres del ambiente, por ejemplo mikhuna-dev"
  type        = string
}

variable "sns_topic_arn" {
  description = "ARN del tema SNS de alertas"
  type        = string
}

variable "api_nombre" {
  description = "Nombre de la API REST"
  type        = string
}

variable "etapa" {
  description = "Etapa de la API REST"
  type        = string
}

variable "aurora_cluster_id" {
  description = "Identificador del clúster de Aurora"
  type        = string
}

variable "notificaciones_function_name" {
  description = "Nombre de la Lambda de Notificaciones"
  type        = string
}
