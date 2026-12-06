variable "ambiente" {
  description = "Nombre del ambiente: dev, qa o prod"
  type        = string

  validation {
    condition     = contains(["dev", "qa", "prod"], var.ambiente)
    error_message = "El ambiente debe ser dev, qa o prod."
  }
}

variable "region" {
  description = "Región principal del proyecto"
  type        = string
  default     = "us-east-2"
}

variable "vpc_cidr" {
  description = "Bloque CIDR de la VPC del ambiente"
  type        = string
}

variable "zonas" {
  description = "Las dos zonas de disponibilidad de las subredes privadas"
  type        = list(string)
  default     = ["us-east-2a", "us-east-2b"]
}

variable "account_id" {
  description = "ID de la cuenta de AWS donde se despliega el proyecto"
  type        = string
}
