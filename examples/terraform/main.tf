# Open in any editor with terraform-ls. Tests:
#   - terraform-ls: hover on `resource` / `local_file` shows attribute docs,
#     completion on resource arguments, jump-to-def across files
#   - tflint: catches deprecated syntax, unused declarations
#   - format-on-save: terraform fmt (canonical 2-space indent, aligned `=`)
#
# This example uses the local provider so there's nothing to authenticate.
# Run it without leaving the directory:
#   terraform init && terraform plan && terraform apply -auto-approve

terraform {
  required_version = ">= 1.5"

  required_providers {
    local = {
      source  = "hashicorp/local"
      version = "~> 2.5"
    }
  }
}

resource "local_file" "greeting" {
  filename        = "${path.module}/build/hello.txt"
  content         = "Hello from ${var.who}, terraform ${terraform.workspace}.\n"
  file_permission = "0644"
}

output "written_path" {
  value       = local_file.greeting.filename
  description = "Where the rendered file landed."
}

# tflint should flag this with `terraform_unused_declarations` — the local
# is declared but never referenced anywhere in the project. Left here so
# the linter has something to say when you open the file.
locals {
  unused_local = "intentionally never read"
}
