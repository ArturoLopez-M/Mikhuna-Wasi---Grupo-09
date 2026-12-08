output "vault_name" {
  description = "Nombre de la bóveda de respaldos"
  value       = aws_backup_vault.this.name
}
