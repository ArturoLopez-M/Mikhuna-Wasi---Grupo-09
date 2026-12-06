# API Gateway REST regional. El token de Cognito se valida en el autorizador de la
# API, nunca en las Lambdas de la VPC. Las escrituras van directo a la cola SQS de
# su módulo y las lecturas a la Lambda Lectura y Configuración.
locals {
  scopes = ["aws.cognito.signin.user.admin"]

  # Acciones de un pedido, cada una con la cola de su módulo.
  acciones_sqs = {
    cancel          = "pedidos"
    start-preparing = "cocina"
    mark-ready      = "cocina"
    payment         = "pagos"
    assign          = "delivery"
    dispatch        = "delivery"
    deliver         = "delivery"
    delivery-failed = "delivery"
  }

  # Escrituras: clave de ruta -> módulo, método, id del recurso y su ruta completa.
  escrituras = merge(
    {
      "crear-pedido" = {
        modulo     = "pedidos"
        recurso_id = aws_api_gateway_resource.orders.id
      }
    },
    {
      for accion, modulo in local.acciones_sqs : accion => {
        modulo     = modulo
        recurso_id = aws_api_gateway_resource.accion[accion].id
      }
    },
  )

  # Lecturas y configuración: método sobre un recurso, hacia la Lambda proxy.
  lecturas = {
    "get-orders"    = { metodo = "GET", recurso_id = aws_api_gateway_resource.orders.id }
    "get-order"     = { metodo = "GET", recurso_id = aws_api_gateway_resource.order_id.id }
    "get-me"        = { metodo = "GET", recurso_id = aws_api_gateway_resource.me.id }
    "get-config"    = { metodo = "GET", recurso_id = aws_api_gateway_resource.config.id }
    "patch-config"  = { metodo = "PATCH", recurso_id = aws_api_gateway_resource.config.id }
    "get-products"  = { metodo = "GET", recurso_id = aws_api_gateway_resource.products.id }
    "post-products" = { metodo = "POST", recurso_id = aws_api_gateway_resource.products.id }
    "patch-product" = { metodo = "PATCH", recurso_id = aws_api_gateway_resource.product_id.id }
  }

  modulos = toset(values(local.acciones_sqs))

  # Plantilla VTL del mensaje que se deja en la cola. Se arma con #set porque dentro de
  # un texto entre comillas VTL no evalúa directivas. replaceAll quita el escape de la comilla simple que
  # escapeJavaScript agrega y que no es válido en JSON. Del id y de las cabeceras solo se
  # envía lo que llegó, y de las cabeceras solo Idempotency-Key: el token de Cognito no
  # debe quedar guardado en la cola.
  plantilla_sqs = join("\n", [
    "#set($id = $util.escapeJavaScript($input.params('id')).replaceAll(\"\\\\'\", \"'\"))",
    "#set($idem = \"\")",
    "#foreach($k in $input.params().header.keySet())#if($k.toLowerCase() == \"idempotency-key\")#set($idem = $input.params().header.get($k))#end#end",
    "#set($idem = $util.escapeJavaScript($idem).replaceAll(\"\\\\'\", \"'\"))",
    "#set($cuerpo = $util.escapeJavaScript($input.body).replaceAll(\"\\\\'\", \"'\"))",
    "#set($ruta = \"\")",
    "#if($id != \"\")#set($ruta = \"\"\"id\"\": \"\"$id\"\"\")#end",
    "#set($cab = \"\")",
    "#if($idem != \"\")#set($cab = \"\"\"Idempotency-Key\"\": \"\"$idem\"\"\")#end",
    "#set($msg = \"{\"\"method\"\": \"\"$context.httpMethod\"\", \"\"resource\"\": \"\"$context.resourcePath\"\", \"\"pathParameters\"\": {$ruta}, \"\"headers\"\": {$cab}, \"\"body\"\": \"\"$cuerpo\"\", \"\"sub\"\": \"\"$context.authorizer.claims.sub\"\", \"\"requestId\"\": \"\"$context.requestId\"\"}\")",
    "Action=SendMessage&MessageBody=$util.urlEncode($msg)",
  ])
}

resource "aws_api_gateway_rest_api" "this" {
  name = "${var.prefijo}-rest"

  endpoint_configuration {
    types = ["REGIONAL"]
  }

  tags = { Name = "${var.prefijo}-rest" }
}

resource "aws_api_gateway_authorizer" "cognito" {
  name            = "${var.prefijo}-cognito"
  rest_api_id     = aws_api_gateway_rest_api.this.id
  type            = "COGNITO_USER_POOLS"
  provider_arns   = [var.user_pool_arn]
  identity_source = "method.request.header.Authorization"
}

# Árbol de recursos: /api/v1/{orders, me, restaurant/config, products}.
resource "aws_api_gateway_resource" "api" {
  rest_api_id = aws_api_gateway_rest_api.this.id
  parent_id   = aws_api_gateway_rest_api.this.root_resource_id
  path_part   = "api"
}

resource "aws_api_gateway_resource" "v1" {
  rest_api_id = aws_api_gateway_rest_api.this.id
  parent_id   = aws_api_gateway_resource.api.id
  path_part   = "v1"
}

resource "aws_api_gateway_resource" "orders" {
  rest_api_id = aws_api_gateway_rest_api.this.id
  parent_id   = aws_api_gateway_resource.v1.id
  path_part   = "orders"
}

resource "aws_api_gateway_resource" "order_id" {
  rest_api_id = aws_api_gateway_rest_api.this.id
  parent_id   = aws_api_gateway_resource.orders.id
  path_part   = "{id}"
}

resource "aws_api_gateway_resource" "accion" {
  for_each = local.acciones_sqs

  rest_api_id = aws_api_gateway_rest_api.this.id
  parent_id   = aws_api_gateway_resource.order_id.id
  path_part   = each.key
}

resource "aws_api_gateway_resource" "me" {
  rest_api_id = aws_api_gateway_rest_api.this.id
  parent_id   = aws_api_gateway_resource.v1.id
  path_part   = "me"
}

resource "aws_api_gateway_resource" "restaurant" {
  rest_api_id = aws_api_gateway_rest_api.this.id
  parent_id   = aws_api_gateway_resource.v1.id
  path_part   = "restaurant"
}

resource "aws_api_gateway_resource" "config" {
  rest_api_id = aws_api_gateway_rest_api.this.id
  parent_id   = aws_api_gateway_resource.restaurant.id
  path_part   = "config"
}

resource "aws_api_gateway_resource" "products" {
  rest_api_id = aws_api_gateway_rest_api.this.id
  parent_id   = aws_api_gateway_resource.v1.id
  path_part   = "products"
}

resource "aws_api_gateway_resource" "product_id" {
  rest_api_id = aws_api_gateway_rest_api.this.id
  parent_id   = aws_api_gateway_resource.products.id
  path_part   = "{id}"
}

# ---------------------------------------------------------------------------
# Escrituras: integración directa con SQS, sin función intermedia.
# ---------------------------------------------------------------------------
data "aws_iam_policy_document" "confianza_apigw" {
  statement {
    effect  = "Allow"
    actions = ["sts:AssumeRole"]

    principals {
      type        = "Service"
      identifiers = ["apigateway.amazonaws.com"]
    }
  }
}

data "aws_iam_policy_document" "enviar_a_cola" {
  for_each = local.modulos

  statement {
    effect    = "Allow"
    actions   = ["sqs:SendMessage"]
    resources = [var.colas[each.key].arn]
  }
}

resource "aws_iam_role" "sqs" {
  for_each = local.modulos

  name               = "${var.prefijo}-apigw-sqs-${each.key}"
  assume_role_policy = data.aws_iam_policy_document.confianza_apigw.json
}

resource "aws_iam_role_policy" "sqs" {
  for_each = local.modulos

  name   = "enviar-a-su-cola"
  role   = aws_iam_role.sqs[each.key].id
  policy = data.aws_iam_policy_document.enviar_a_cola[each.key].json
}

resource "aws_api_gateway_method" "escritura" {
  for_each = local.escrituras

  rest_api_id          = aws_api_gateway_rest_api.this.id
  resource_id          = each.value.recurso_id
  http_method          = "POST"
  authorization        = "COGNITO_USER_POOLS"
  authorizer_id        = aws_api_gateway_authorizer.cognito.id
  authorization_scopes = local.scopes
}

# El mensaje lleva lo que el backend espera. De las cabeceras solo viaja
# Idempotency-Key: el token de Cognito no debe quedar guardado en la cola.
resource "aws_api_gateway_integration" "escritura" {
  for_each = local.escrituras

  rest_api_id             = aws_api_gateway_rest_api.this.id
  resource_id             = each.value.recurso_id
  http_method             = aws_api_gateway_method.escritura[each.key].http_method
  type                    = "AWS"
  integration_http_method = "POST"
  uri                     = "arn:aws:apigateway:${var.region}:sqs:path/${var.account_id}/${var.colas[each.value.modulo].nombre}"
  credentials             = aws_iam_role.sqs[each.value.modulo].arn
  passthrough_behavior    = "NEVER"

  request_parameters = {
    "integration.request.header.Content-Type" = "'application/x-www-form-urlencoded'"
  }

  request_templates = {
    "application/json" = local.plantilla_sqs
  }
}

resource "aws_api_gateway_method_response" "escritura" {
  for_each = local.escrituras

  rest_api_id = aws_api_gateway_rest_api.this.id
  resource_id = each.value.recurso_id
  http_method = aws_api_gateway_method.escritura[each.key].http_method
  status_code = "202"
}

resource "aws_api_gateway_integration_response" "escritura" {
  for_each = local.escrituras

  rest_api_id = aws_api_gateway_rest_api.this.id
  resource_id = each.value.recurso_id
  http_method = aws_api_gateway_method.escritura[each.key].http_method
  status_code = aws_api_gateway_method_response.escritura[each.key].status_code

  response_templates = {
    "application/json" = "{\"requestId\": \"$context.requestId\"}"
  }

  depends_on = [aws_api_gateway_integration.escritura]
}

# ---------------------------------------------------------------------------
# Lecturas y configuración: Lambda Lectura y Configuración, sin cola.
# ---------------------------------------------------------------------------
resource "aws_api_gateway_method" "lectura" {
  for_each = local.lecturas

  rest_api_id          = aws_api_gateway_rest_api.this.id
  resource_id          = each.value.recurso_id
  http_method          = each.value.metodo
  authorization        = "COGNITO_USER_POOLS"
  authorizer_id        = aws_api_gateway_authorizer.cognito.id
  authorization_scopes = local.scopes
}

resource "aws_api_gateway_integration" "lectura" {
  for_each = local.lecturas

  rest_api_id             = aws_api_gateway_rest_api.this.id
  resource_id             = each.value.recurso_id
  http_method             = aws_api_gateway_method.lectura[each.key].http_method
  type                    = "AWS_PROXY"
  integration_http_method = "POST"
  uri                     = var.lectura_invoke_arn
}

resource "aws_lambda_permission" "lectura" {
  statement_id  = "InvocarDesdeApiRest"
  action        = "lambda:InvokeFunction"
  function_name = var.lectura_function_name
  principal     = "apigateway.amazonaws.com"
  source_arn    = "${aws_api_gateway_rest_api.this.execution_arn}/*/*"
}

# ---------------------------------------------------------------------------
# Despliegue y etapa.
# ---------------------------------------------------------------------------
resource "aws_api_gateway_deployment" "this" {
  rest_api_id = aws_api_gateway_rest_api.this.id

  triggers = {
    redeploy = sha1(jsonencode([
      aws_api_gateway_resource.accion,
      aws_api_gateway_method.escritura,
      aws_api_gateway_integration.escritura,
      aws_api_gateway_integration_response.escritura,
      aws_api_gateway_method.lectura,
      aws_api_gateway_integration.lectura,
      aws_api_gateway_authorizer.cognito,
    ]))
  }

  lifecycle {
    create_before_destroy = true
  }
}

resource "aws_api_gateway_stage" "this" {
  rest_api_id   = aws_api_gateway_rest_api.this.id
  deployment_id = aws_api_gateway_deployment.this.id
  stage_name    = var.etapa

  tags = { Name = "${var.prefijo}-rest-${var.etapa}" }
}

# Límite de peticiones por segundo para proteger al resto del sistema.
resource "aws_api_gateway_method_settings" "limite" {
  rest_api_id = aws_api_gateway_rest_api.this.id
  stage_name  = aws_api_gateway_stage.this.stage_name
  method_path = "*/*"

  settings {
    throttling_rate_limit  = var.limite_por_segundo
    throttling_burst_limit = var.limite_rafaga
  }
}
