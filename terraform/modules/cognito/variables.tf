variable "prefijo" {
  description = "Prefijo de nombres del ambiente, por ejemplo mikhuna-dev"
  type        = string
}

variable "roles" {
  description = "Roles del sistema; cada uno es un grupo del User Pool"
  type        = set(string)
  default     = ["admin", "waiter", "kitchen", "cashier", "delivery"]
}
