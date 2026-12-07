variable "prefijo" {
  description = "Prefijo de nombres del ambiente, por ejemplo mikhuna-dev"
  type        = string
}

variable "distribucion_id" {
  description = "ID de la distribución de CloudFront"
  type        = string
}

variable "correo" {
  description = "Correo del equipo técnico que recibe las alertas"
  type        = string
}
