variable "prefijo" {
  description = "Prefijo de nombres del ambiente, por ejemplo mikhuna-dev"
  type        = string
}

variable "limite_por_ip" {
  description = "Peticiones permitidas por IP en una ventana de 5 minutos"
  type        = number
  default     = 2000
}

variable "log_group_arn" {
  description = "ARN del log group donde el WAF registra las peticiones; su nombre empieza con aws-waf-logs-"
  type        = string
}
