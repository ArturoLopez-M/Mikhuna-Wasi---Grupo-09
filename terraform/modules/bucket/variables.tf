variable "nombre" {
  description = "Nombre completo del bucket, con el prefijo del ambiente"
  type        = string
}

variable "force_destroy" {
  description = "Permite destruir el bucket aunque tenga objetos"
  type        = bool
  default     = true
}
