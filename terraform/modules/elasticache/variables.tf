variable "prefijo" {
  description = "Prefijo de nombres del ambiente, por ejemplo mikhuna-dev"
  type        = string
}

variable "subredes" {
  description = "Subredes privadas donde viven los nodos"
  type        = list(string)
}

variable "security_group_id" {
  description = "Security group de ElastiCache, creado en la capa de red"
  type        = string
}

variable "tipo_nodo" {
  description = "Tipo de nodo de ElastiCache"
  type        = string
}

variable "con_replica" {
  description = "Agrega una réplica en la segunda zona (solo prod)"
  type        = bool
}

variable "version_motor" {
  description = "Versión de Redis"
  type        = string
  default     = "7.1"
}
