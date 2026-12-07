variable "prefijo" {
  description = "Prefijo de nombres del ambiente, por ejemplo mikhuna-dev"
  type        = string
}

variable "aurora_cluster_arn" {
  description = "ARN del clúster de Aurora que se respalda"
  type        = string
}

variable "sns_topic_arn" {
  description = "ARN del tema SNS de alertas"
  type        = string
}

variable "respaldo_completo" {
  description = "Si es true agrega la copia semanal y la continua; si es false solo hay la diaria"
  type        = bool
}

variable "retencion_diaria_dias" {
  description = "Días que se conserva la copia diaria"
  type        = number
}

variable "retencion_semanal_dias" {
  description = "Días que se conserva la copia semanal (12 meses)"
  type        = number
  default     = 365
}

variable "retencion_continua_dias" {
  description = "Días de recuperación a un punto en el tiempo"
  type        = number
  default     = 30
}

variable "force_destroy" {
  description = "Permite destruir la bóveda aunque tenga puntos de recuperación"
  type        = bool
}
