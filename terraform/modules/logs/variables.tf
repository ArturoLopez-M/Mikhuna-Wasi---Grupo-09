variable "prefijo" {
  description = "Prefijo de nombres del ambiente, por ejemplo mikhuna-dev"
  type        = string
}

variable "log_groups" {
  description = "Nombres completos de los log groups que se crean cifrados con la clave del módulo"
  type        = set(string)
  default     = []
}

variable "retencion_dias" {
  description = "Días que se conservan los logs"
  type        = number
  default     = 365
}

variable "account_id" {
  description = "ID de la cuenta de AWS, usado en la política de la clave KMS"
  type        = string
}
