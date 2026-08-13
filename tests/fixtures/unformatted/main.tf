terraform {
  required_version="~> 1.9"
}

resource "null_resource" "example" {
  triggers = {
    run = "now"
  }
}
