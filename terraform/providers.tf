provider "aws" {
  region = var.region

  default_tags {
    tags = {
      Proyecto        = "Mikhuna Wasi"
      Ambiente        = var.ambiente
      AdministradoPor = "Terraform"
    }
  }
}
