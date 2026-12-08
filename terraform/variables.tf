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

variable "aurora_acu_min" {
  description = "Capacidad mínima de Aurora Serverless v2, en ACU"
  type        = number
}

variable "aurora_acu_max" {
  description = "Capacidad máxima de Aurora Serverless v2, en ACU"
  type        = number
}

variable "aurora_con_lector" {
  description = "Crea la instancia de lectura de Aurora y el endpoint de lectura del proxy"
  type        = bool
}

variable "elasticache_tipo_nodo" {
  description = "Tipo de nodo de ElastiCache"
  type        = string
}

variable "elasticache_con_replica" {
  description = "Agrega la réplica de ElastiCache en la segunda zona"
  type        = bool
}

variable "api_limite_por_segundo" {
  description = "Límite de peticiones por segundo de las APIs REST y WebSocket"
  type        = number
}

variable "api_limite_rafaga" {
  description = "Ráfaga máxima de peticiones de las APIs REST y WebSocket"
  type        = number
}

variable "cloudfront_clase_de_precio" {
  description = "Clase de precio de CloudFront"
  type        = string
}

variable "dominio" {
  description = "Dominio propio del sistema; vacío para usar el dominio por defecto de CloudFront"
  type        = string
  default     = ""
}

variable "correo_alertas" {
  description = "Correo del equipo técnico que recibe las alertas de SNS"
  type        = string
  default     = "jlopezm8@upao.edu.pe"
}

variable "respaldo_completo" {
  description = "Si es true agrega al respaldo diario la copia semanal y la continua"
  type        = bool
}

variable "respaldo_retencion_diaria_dias" {
  description = "Días que se conserva la copia diaria de Aurora"
  type        = number
}
