variable "prefijo" {
  description = "Prefijo de nombres del ambiente, por ejemplo mikhuna-dev"
  type        = string
}

variable "etapa" {
  description = "Nombre de la etapa de las APIs REST y WebSocket"
  type        = string
}

variable "bucket_id" {
  description = "Nombre del bucket de la web"
  type        = string
}

variable "bucket_arn" {
  description = "ARN del bucket de la web"
  type        = string
}

variable "bucket_dominio_regional" {
  description = "Dominio regional del bucket de la web"
  type        = string
}

variable "api_rest_dominio" {
  description = "Dominio de la API REST"
  type        = string
}

variable "api_websocket_dominio" {
  description = "Dominio de la API WebSocket"
  type        = string
}

variable "web_acl_arn" {
  description = "ARN del web ACL de WAF"
  type        = string
}

variable "clase_de_precio" {
  description = "Clase de precio de CloudFront"
  type        = string
}

variable "dominio" {
  description = "Dominio propio; vacío para usar el dominio por defecto de CloudFront"
  type        = string
  default     = ""
}

variable "certificado_arn" {
  description = "ARN del certificado de ACM, solo si hay dominio propio"
  type        = string
  default     = null
}
