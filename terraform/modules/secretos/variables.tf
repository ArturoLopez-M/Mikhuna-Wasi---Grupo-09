variable "prefijo" {
  description = "Prefijo de nombres del ambiente, por ejemplo mikhuna-dev"
  type        = string
}

variable "usuario" {
  description = "Nombre del usuario administrador de la base"
  type        = string
  default     = "mikhuna_admin"
}
