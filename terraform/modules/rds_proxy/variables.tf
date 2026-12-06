variable "prefijo" {
  description = "Prefijo de nombres del ambiente, por ejemplo mikhuna-dev"
  type        = string
}

variable "subredes" {
  description = "Subredes privadas del proxy"
  type        = list(string)
}

variable "security_group_id" {
  description = "Security group de RDS Proxy, creado en la capa de red"
  type        = string
}

variable "secret_arn" {
  description = "ARN del secreto con la credencial de Aurora"
  type        = string
}

variable "cluster_id" {
  description = "Identificador del cluster Aurora al que apunta el proxy"
  type        = string
}

variable "con_lector" {
  description = "Crea el endpoint de solo lectura (solo prod, donde hay instancia de lectura)"
  type        = bool
}
