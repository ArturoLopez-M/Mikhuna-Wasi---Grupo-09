output "endpoint_https" {
  description = "URL https de la etapa, para que Notificaciones envíe mensajes (WEBSOCKET_ENDPOINT)"
  value       = "https://${aws_apigatewayv2_api.this.id}.execute-api.${data.aws_region.current.name}.amazonaws.com/${aws_apigatewayv2_stage.this.name}"
}

output "endpoint_wss" {
  description = "URL wss a la que se conectan las pantallas"
  value       = "wss://${aws_apigatewayv2_api.this.id}.execute-api.${data.aws_region.current.name}.amazonaws.com/${aws_apigatewayv2_stage.this.name}"
}

output "execution_arn" {
  description = "ARN de ejecución de la API WebSocket"
  value       = aws_apigatewayv2_api.this.execution_arn
}

output "dominio" {
  description = "Dominio de la API WebSocket, para el origen de CloudFront"
  value       = "${aws_apigatewayv2_api.this.id}.execute-api.${data.aws_region.current.name}.amazonaws.com"
}
