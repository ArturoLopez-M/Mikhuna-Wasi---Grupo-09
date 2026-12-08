# API Gateway WebSocket. El Autorizador WebSocket valida el token de Cognito al
# abrir la conexión y Lectura y Configuración registra y borra la conexión en la
# tabla Conexiones. No hay ruta $default: el cliente no envía mensajes, las
# acciones van por la API REST.
resource "aws_apigatewayv2_api" "this" {
  name                       = "${var.prefijo}-websocket"
  protocol_type              = "WEBSOCKET"
  route_selection_expression = "$request.body.action"

  tags = { Name = "${var.prefijo}-websocket" }
}

resource "aws_apigatewayv2_authorizer" "token" {
  api_id           = aws_apigatewayv2_api.this.id
  name             = "${var.prefijo}-autorizador-ws"
  authorizer_type  = "REQUEST"
  authorizer_uri   = var.autorizador_invoke_arn
  identity_sources = ["route.request.querystring.token"]
}

resource "aws_apigatewayv2_integration" "lectura" {
  api_id           = aws_apigatewayv2_api.this.id
  integration_type = "AWS_PROXY"
  integration_uri  = var.lectura_invoke_arn
}

resource "aws_apigatewayv2_route" "connect" {
  api_id             = aws_apigatewayv2_api.this.id
  route_key          = "$connect"
  authorization_type = "CUSTOM"
  authorizer_id      = aws_apigatewayv2_authorizer.token.id
  target             = "integrations/${aws_apigatewayv2_integration.lectura.id}"
}

resource "aws_apigatewayv2_route" "disconnect" {
  api_id    = aws_apigatewayv2_api.this.id
  route_key = "$disconnect"
  target    = "integrations/${aws_apigatewayv2_integration.lectura.id}"
}

resource "aws_apigatewayv2_stage" "this" {
  api_id      = aws_apigatewayv2_api.this.id
  name        = var.etapa
  auto_deploy = true

  default_route_settings {
    throttling_rate_limit  = var.limite_por_segundo
    throttling_burst_limit = var.limite_rafaga
  }

  tags = { Name = "${var.prefijo}-websocket-${var.etapa}" }
}

resource "aws_lambda_permission" "lectura" {
  statement_id  = "InvocarDesdeWebSocket"
  action        = "lambda:InvokeFunction"
  function_name = var.lectura_function_name
  principal     = "apigateway.amazonaws.com"
  source_arn    = "${aws_apigatewayv2_api.this.execution_arn}/*/*"
}

resource "aws_lambda_permission" "autorizador" {
  statement_id  = "InvocarComoAutorizador"
  action        = "lambda:InvokeFunction"
  function_name = var.autorizador_function_name
  principal     = "apigateway.amazonaws.com"
  source_arn    = "${aws_apigatewayv2_api.this.execution_arn}/authorizers/${aws_apigatewayv2_authorizer.token.id}"
}
data "aws_region" "current" {}
