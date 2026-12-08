variable "prefijo" {
  description = "Prefijo de nombres del ambiente, por ejemplo mikhuna-dev"
  type        = string
}

variable "nombre" {
  description = "Nombre corto de la función, por ejemplo pedidos"
  type        = string
}

variable "codigo_dir" {
  description = "Carpeta con el código empaquetado, backend/dist/<nombre>"
  type        = string
}

variable "runtime" {
  description = "Runtime de la función"
  type        = string
  default     = "nodejs22.x"
}

variable "memoria_mb" {
  description = "Memoria de la función, en MB"
  type        = number
}

variable "timeout_segundos" {
  description = "Tiempo máximo de ejecución, en segundos"
  type        = number
}

variable "variables_entorno" {
  description = "Variables de entorno de la función"
  type        = map(string)
  default     = {}
}

variable "log_group_arn" {
  description = "ARN del log group de la función"
  type        = string
}

variable "log_group_nombre" {
  description = "Nombre del log group de la función"
  type        = string
}

variable "en_vpc" {
  description = "Coloca la función dentro de la VPC privada"
  type        = bool
  default     = false
}

variable "subredes" {
  description = "Subredes privadas, solo si va en la VPC"
  type        = list(string)
  default     = []
}

variable "security_group_ids" {
  description = "Security groups de la función, solo si va en la VPC"
  type        = list(string)
  default     = []
}

variable "permisos" {
  description = "Permisos propios de la función, por identificador de la declaración"
  type = map(object({
    acciones = list(string)
    recursos = list(string)
  }))
  default = {}
}
