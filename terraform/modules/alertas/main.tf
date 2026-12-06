# Tema SNS del equipo técnico. Las alarmas de CloudWatch publican aquí. Las
# suscripciones por correo se agregan en la capa de monitoreo.
resource "aws_sns_topic" "this" {
  name = "${var.prefijo}-alertas"

  tags = { Name = "${var.prefijo}-alertas" }
}
