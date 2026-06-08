{ pkgs, ... }:
{
  userSettings = {
    "editor.formatOnSave" = true;
    "editor.fontFamily" = "JetBrainsMono Nerd Font";
    "telemetry.telemetryLevel" = "off";
    "update.mode" = "none";
    "extensions.autoCheckUpdates" = false;

    "[javascript]"."editor.defaultFormatter" = "biomejs.biome";
    "[typescript]"."editor.defaultFormatter" = "biomejs.biome";
    "[typescriptreact]"."editor.defaultFormatter" = "biomejs.biome";

    "rust-analyzer.check.command" = "clippy";
    "rust-analyzer.cargo.buildScripts.enable" = true;
    # rust-bin.stable.latest.default does NOT ship rust-analyzer as a binary
    # unless you .override with extensions. Use the standalone nixpkgs
    # package — same fix as helix-parts.nix and zed-parts.nix.
    "rust-analyzer.server.path" = "${pkgs.rust-analyzer}/bin/rust-analyzer";

    "tinymist.serverPath" = "${pkgs.tinymist}/bin/tinymist";
    "tinymist.formatterMode" = "typstyle";
    # In-editor preview pane is flaky (WebView ↔ asExternalUri issues on
    # local Linux). Compile-on-save + open the PDF in a VSCode tab via the
    # `tomoki1207.pdf` extension instead — same result, no WebView.
    "tinymist.exportPdf" = "onSave";
    "tinymist.showExportFileIn" = "editorTab";

    "lldb.library" =
      "${pkgs.vscode-extensions.vadimcn.vscode-lldb}/share/vscode/extensions/vadimcn.vscode-lldb/lldb/lib/liblldb.so";

    # nix-ide
    # NOTE: statix and deadnix are intentionally NOT wired here. The
    # `jnoortheen.nix-ide` extension (v0.5.9) exposes only 5 settings —
    # `serverPath`, `serverSettings`, `formatterPath`, `enableLanguageServer`,
    # `hiddenLanguageServerErrors` — and no `linterPath` equivalent. There is
    # no statix or deadnix VSCode extension in the marketplace. For VSCode
    # users specifically, run `statix check` / `deadnix` in the integrated
    # terminal (or via a project-local `.vscode/tasks.json`). Helix, Zed,
    # Neovim, and Emacs surface these as in-buffer diagnostics — VSCode is
    # the lone exception in the dev-env.
    "nix.enableLanguageServer" = true;
    "nix.serverPath" = "${pkgs.nixd}/bin/nixd";
    "[nix]"."editor.defaultFormatter" = "kamadorueda.alejandra";

    # Terraform / OpenTofu. VSCode's Terraform extension uses terraform-ls;
    # tofu-ls is installed separately for OpenTofu-specific editor wiring.
    "terraform.languageServer.path" = "${pkgs.terraform-ls}/bin/terraform-ls";

    # Ansible — point at the LSP from nixpkgs instead of the bundled npm one
    "ansible.ansibleLint.path" = "${pkgs.ansible-lint}/bin/ansible-lint";
    "ansible.ansible.path" = "${pkgs.ansible}/bin/ansible";
    # The ansible extension needs a *Python interpreter* here, not the
    # `ansible` wrapper script. Was pointed at ${pkgs.ansible}/bin/ansible
    # which silently degraded the extension's introspection — fixed.
    "ansible.python.interpreterPath" = "${pkgs.python3}/bin/python3";

    # Python — basedpyright as LSP, ruff for format + lint. We disable the
    # ms-python.python extension's bundled language server so basedpyright
    # wins, and route .py formatting to the ruff extension.
    "python.languageServer" = "None";
    "basedpyright.analysis.typeCheckingMode" = "basic";
    "[python]"."editor.defaultFormatter" = "charliermarsh.ruff";
    "[python]"."editor.codeActionsOnSave"."source.fixAll" = "explicit";
  };

  keybindings = [
    {
      key = "ctrl+k ctrl+t";
      command = "workbench.action.selectTheme";
    }
  ];
}
