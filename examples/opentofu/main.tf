# Same shape as ../terraform/main.tf but with an `.opentofu/` marker so an
# editor opting in to tofu-ls per directory picks tofu-ls here instead of
# terraform-ls. Run with `tofu` (not `terraform`):
#   tofu init && tofu apply -auto-approve

terraform {
  required_version = ">= 1.7"

  required_providers {
    local = {
      source  = "hashicorp/local"
      version = "~> 2.5"
    }
  }
}

resource "local_file" "greeting" {
  filename        = "${path.module}/build/hello.txt"
  content         = "Hello from opentofu workspace ${terraform.workspace}.\n"
  file_permission = "0644"
}
