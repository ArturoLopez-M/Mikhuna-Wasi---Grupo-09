# Identidad de los usuarios. Los tokens de acceso duran 5 minutos (informe). El
# bloqueo temporal tras 5 intentos fallidos es un comportamiento fijo de Cognito;
# el cierre de sesión por inactividad lo hace la aplicación.
resource "aws_cognito_user_pool" "this" {
  name = var.prefijo

  username_attributes      = ["email"]
  auto_verified_attributes = ["email"]
  deletion_protection      = "INACTIVE"

  tags = { Name = var.prefijo }
}

# Cliente público de la aplicación web: sin secreto, porque corre en el navegador.
resource "aws_cognito_user_pool_client" "web" {
  name         = "${var.prefijo}-web"
  user_pool_id = aws_cognito_user_pool.this.id

  generate_secret = false

  explicit_auth_flows = [
    "ALLOW_USER_PASSWORD_AUTH",
    "ALLOW_USER_SRP_AUTH",
    "ALLOW_REFRESH_TOKEN_AUTH"
  ]

  access_token_validity = 5
  id_token_validity     = 5

  token_validity_units {
    access_token = "minutes"
    id_token     = "minutes"
  }

  enable_token_revocation       = true
  prevent_user_existence_errors = "ENABLED"
}

# Un grupo por rol del sistema. El rol real sale de la base de datos, no del token.
resource "aws_cognito_user_group" "rol" {
  for_each = var.roles

  name         = each.key
  user_pool_id = aws_cognito_user_pool.this.id
  description  = "Rol ${each.key} de Mikhuna Wasi"
}
