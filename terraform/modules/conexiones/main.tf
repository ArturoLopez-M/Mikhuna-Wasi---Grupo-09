# Una fila por pantalla conectada al WebSocket. Los índices y el TTL siguen la
# estructura que documenta backend/src/core/connections.ts.
resource "aws_dynamodb_table" "conexiones" {
  name         = "${var.prefijo}-Conexiones"
  billing_mode = "PAY_PER_REQUEST"
  hash_key     = "connectionId"

  attribute {
    name = "connectionId"
    type = "S"
  }

  attribute {
    name = "restaurantId"
    type = "S"
  }

  attribute {
    name = "role"
    type = "S"
  }

  attribute {
    name = "userId"
    type = "S"
  }

  global_secondary_index {
    name            = "restaurante-rol"
    hash_key        = "restaurantId"
    range_key       = "role"
    projection_type = "ALL"
  }

  global_secondary_index {
    name            = "usuario"
    hash_key        = "userId"
    projection_type = "ALL"
  }

  ttl {
    attribute_name = "expiresAt"
    enabled        = true
  }

  server_side_encryption {
    enabled = true
  }
}
