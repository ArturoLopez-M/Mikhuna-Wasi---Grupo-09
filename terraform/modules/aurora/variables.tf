variable "prefijo" {
  description = "Prefijo de nombres del ambiente, por ejemplo mikhuna-dev"
  type        = string
}

variable "subredes" {
  description = "Subredes privadas donde vive el cluster"
  type        = list(string)
}

variable "security_group_id" {
  description = "Security group de Aurora, creado en la capa de red"
  type        = string
}

variable "usuario" {
  description = "Usuario administrador de la base"
  type        = string
}

variable "password" {
  description = "Contraseña del usuario administrador"
  type        = string
  sensitive   = true
}

variable "nombre_base" {
  description = "Nombre de la base de datos inicial"
  type        = string
  default     = "mikhuna"
}

variable "version_motor" {
  description = "Versión de Aurora PostgreSQL"
  type        = string
  default     = "16.13"
}

variable "acu_min" {
  description = "Capacidad mínima en ACU"
  type        = number
}

variable "acu_max" {
  description = "Capacidad máxima en ACU"
  type        = number
}

variable "con_lector" {
  description = "Crea la instancia de lectura (solo prod)"
  type        = bool
}
