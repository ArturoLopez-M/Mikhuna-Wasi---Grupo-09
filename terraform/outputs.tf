output "vpc_id" {
  description = "ID de la VPC del ambiente"
  value       = module.red.vpc_id
}

output "subredes_privadas" {
  description = "IDs de las subredes privadas"
  value       = module.red.subredes_privadas
}

output "security_groups" {
  description = "IDs de los grupos de seguridad, por función"
  value       = module.red.security_groups
}
