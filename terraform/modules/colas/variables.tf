variable "prefijo" {
  description = "Prefijo de nombres del ambiente, por ejemplo mikhuna-dev"
  type        = string
}

variable "modulos" {
  description = "Módulos de escritura; cada uno recibe una cola y su DLQ"
  type        = set(string)
  default     = ["pedidos", "cocina", "pagos", "delivery"]
}

variable "sns_topic_arn" {
  description = "Tema SNS al que avisan las alarmas de las DLQ"
  type        = string
}

variable "max_receive_count" {
  description = "Intentos antes de enviar el mensaje a la DLQ"
  type        = number
  default     = 3
}

variable "visibility_timeout_segundos" {
  description = "Tiempo que un mensaje queda oculto mientras la Lambda lo procesa; debe superar el timeout de la Lambda"
  type        = number
  default     = 60
}

variable "retencion_segundos" {
  description = "Tiempo que una cola conserva un mensaje sin procesar, en segundos"
  type        = number
  default     = 345600
}

variable "retencion_dlq_segundos" {
  description = "Tiempo que una DLQ conserva los mensajes para revisarlos y reenviarlos, en segundos"
  type        = number
  default     = 1209600
}
