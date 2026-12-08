variable "prefijo" {
  description = "Prefijo de nombres del ambiente, por ejemplo mikhuna-dev"
  type        = string
}

variable "etapa" {
  description = "Nombre de la etapa de la API"
  type        = string
}

variable "region" {
  description = "Región de AWS"
  type        = string
}

variable "account_id" {
  description = "ID de la cuenta de AWS"
  type        = string
}

variable "user_pool_arn" {
  description = "ARN del User Pool de Cognito que valida el autorizador"
  type        = string
}

variable "colas" {
  description = "Cola de cada módulo, con su nombre y su ARN"
  type        = map(object({ arn = string, nombre = string }))
}

variable "lectura_invoke_arn" {
  description = "ARN de invocación de la Lambda Lectura y Configuración"
  type        = string
}

variable "lectura_function_name" {
  description = "Nombre de la Lambda Lectura y Configuración"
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
