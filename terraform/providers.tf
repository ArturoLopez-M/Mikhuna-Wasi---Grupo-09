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

# El WAF y el certificado de CloudFront solo pueden crearse en us-east-1.
provider "aws" {
  alias  = "us_east_1"
  region = "us-east-1"

  default_tags {
    tags = {
      Proyecto        = "Mikhuna Wasi"
      Ambiente        = var.ambiente
      AdministradoPor = "Terraform"
    }
  }
}
