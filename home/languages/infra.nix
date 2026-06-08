{ pkgs, ... }:
{
  home.packages = with pkgs; [
    # Ansible
    ansible
    ansible-lint
    ansible-language-server

    # Terraform and OpenTofu share HCL heritage, but each has its own LSP.
    # Editors default to terraform-ls for generic *.tf files; OpenTofu
    # projects can opt into tofu-ls per project/editor to avoid duplicate LSPs.
    terraform
    opentofu
    terraform-ls
    tofu-ls
    tflint
  ];
}
