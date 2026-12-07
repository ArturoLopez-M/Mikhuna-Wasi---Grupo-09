# Tema SNS del equipo técnico. Las alarmas de CloudWatch publican aquí y el aviso
# llega por correo. El destinatario debe confirmar la suscripción desde el mensaje
# que AWS le envía al crearla.
resource "aws_sns_topic" "this" {
  name = "${var.prefijo}-alertas"

  tags = { Name = "${var.prefijo}-alertas" }
}

resource "aws_sns_topic_subscription" "correo" {
  topic_arn = aws_sns_topic.this.arn
  protocol  = "email"
  endpoint  = var.correo
}
