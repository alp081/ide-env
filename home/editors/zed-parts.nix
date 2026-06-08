{ pkgs }:
let
  # Single source of truth for the extension list. The HM module reads this
  # via `programs.zed-editor.extensions` and derives `auto_install_extensions`
  # itself; the standalone wrapper only bakes `userSettings`, so we mirror
  # the same map into userSettings below so both paths land identical config.
  extensionList = [ "nix" "toml" "typst" "terraform" ];
in
{
  extensions = extensionList;

  extraPackages = with pkgs; [
    vtsls
    nodejs_22                       # vtsls launcher is a Node script
    tinymist
    typst                           # `typst watch` for the example PDF workflow
    typstyle
    zathura                         # PDF viewer that auto-reloads on file change
    biome
    prettier
    tailwindcss-language-server
    rust-bin.stable.latest.default  # cargo, rustc, rustfmt, clippy
    rust-analyzer                   # not bundled in rust-bin default; needed by Zed's rust extension
    nixd
    alejandra
    terraform-ls
    tofu-ls
    basedpyright
    ruff
    ansible-language-server
  ];

  userSettings = {
    vim_mode = true;
    format_on_save = "on";
    # Mirror `extensions` into the JSON-shape Zed expects, so the standalone
    # `nix run .#zed` path (which only bakes `userSettings`) also gets the
    # auto-installs. The HM module generates the same key from the
    # `extensions = [...]` list above, so under HM the two are identical.
    auto_install_extensions = pkgs.lib.genAttrs extensionList (_: true);
    lsp = {
      vtsls.binary.path = "${pkgs.vtsls}/bin/vtsls";
      # rust-bin.stable.latest.default does NOT ship rust-analyzer as a
      # binary unless you .override with extensions. Use the standalone
      # nixpkgs package so the path always resolves (same fix as in
      # helix-parts.nix).
      rust-analyzer.binary.path = "${pkgs.rust-analyzer}/bin/rust-analyzer";
      tinymist.binary.path = "${pkgs.tinymist}/bin/tinymist";
      nixd.binary.path = "${pkgs.nixd}/bin/nixd";
      "terraform-ls".binary.path = "${pkgs.terraform-ls}/bin/terraform-ls";
      "tofu-ls".binary.path = "${pkgs.tofu-ls}/bin/tofu-ls";
      basedpyright.binary.path = "${pkgs.basedpyright}/bin/basedpyright-langserver";
      ruff.binary.path = "${pkgs.ruff}/bin/ruff";
      "ansible-language-server".binary = {
        path = "${pkgs.ansible-language-server}/bin/ansible-language-server";
        arguments = [ "--stdio" ];
      };
    };
    languages = {
      TypeScript.language_servers = [ "vtsls" "!typescript-language-server" "..." ];
      Rust.format_on_save = "on";
      Typst.language_servers = [ "tinymist" ];
      Nix = {
        # Force nixd over nil (the Zed nix extension registers both; nil
        # would otherwise be picked by alphabetical default in some cases).
        # statix and deadnix can NOT be surfaced inside Zed without writing
        # a dedicated Zed extension — Zed's `lsp.<name>` config only routes
        # known servers, and there is no extension registering an efm-style
        # wrapper. For statix/deadnix in Zed, run them in the integrated
        # terminal (`statix check`, `deadnix`).
        language_servers = [ "nixd" "!nil" ];
        formatter = {
          external = {
            command = "${pkgs.alejandra}/bin/alejandra";
            arguments = [ "--quiet" "-" ];
          };
        };
      };
      Terraform.language_servers = [ "terraform-ls" ];
      YAML.language_servers = [ "ansible-language-server" ];
      Ansible.language_servers = [ "ansible-language-server" ];
      # For OpenTofu projects, switch this to [ "tofu-ls" ] in user/project settings.
      Python = {
        language_servers = [ "basedpyright" "ruff" ];
        format_on_save = "on";
        formatter = {
          language_server = { name = "ruff"; };
        };
      };
    };
  };
}
