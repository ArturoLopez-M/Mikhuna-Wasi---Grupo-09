variable "prefijo" {
  description = "Prefijo de nombres del ambiente, por ejemplo mikhuna-dev"
  type        = string
}

variable "vpc_cidr" {
  description = "Bloque CIDR de la VPC"
  type        = string
}

variable "zonas" {
  description = "Zonas de disponibilidad de las subredes privadas"
  type        = list(string)

  validation {
    condition     = length(var.zonas) == 2
    error_message = "La red usa exactamente dos zonas de disponibilidad."
  }
}
