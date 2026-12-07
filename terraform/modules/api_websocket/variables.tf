variable "prefijo" {
  description = "Prefijo de nombres del ambiente, por ejemplo mikhuna-dev"
  type        = string
}

variable "etapa" {
  description = "Nombre de la etapa de la API"
  type        = string
}

variable "lectura_invoke_arn" {
  description = "ARN de invocación de la Lambda Lectura y Configuración"
  type        = string
}

variable "lectura_function_name" {
  description = "Nombre de la Lambda Lectura y Configuración"
  type        = string
}

variable "autorizador_invoke_arn" {
  description = "ARN de invocación del Autorizador WebSocket"
  type        = string
}

variable "autorizador_function_name" {
  description = "Nombre de la Lambda del Autorizador WebSocket"
  type        = string
}

variable "limite_por_segundo" {
  description = "Límite de peticiones por segundo"
  type        = number
}

variable "limite_rafaga" {
  description = "Ráfaga máxima de peticiones"
  type        = number
}
