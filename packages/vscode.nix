# Standalone VSCode wrapper with the dev-env extension set baked in.
#
# Settings are NOT baked: `vscode-with-extensions` produces a binary that
# uses your existing `~/.config/Code/User/settings.json`. If you want the
# dev-env's settings as a starting point, copy from `home/shared/vscode-settings.nix`
# (or use the home-manager path instead — see flake.nix#homeConfigurations).
#
# The shell wrapper adds the language toolchains to PATH so that LSPs spawned
# from inside VSCode can find their subprocess tools (rust-analyzer needs
# `cargo metadata`, vtsls needs `node`, ansible-language-server needs
# `python3`, tinymist's preview needs system fonts via fontconfig, etc.).
# Without this, rust-analyzer dies with "Failed to load workspaces" and
# tinymist's preview pane stays empty.
{ pkgs }:
let
  parts = import ../home/editors/vscode-parts.nix { inherit pkgs; };
  vscodeWithExts = pkgs.vscode-with-extensions.override {
    vscode = pkgs.vscode;
    vscodeExtensions = parts.extensions;
  };
in
pkgs.writeShellApplication {
  name = "code";
  runtimeInputs = with pkgs; [
    vscodeWithExts
    # Language toolchains — needed so LSPs can spawn their own subprocesses.
    rust-bin.stable.latest.default  # cargo, rustc, rustfmt, clippy for rust-analyzer
    nodejs_22                        # vtsls + ms-python.python debugger
    typst                            # `typst watch` for the recommended preview workflow
    zathura                          # PDF viewer (auto-reloads on file change)
    python3                          # ansible-language-server / basedpyright
    dejavu_fonts                     # default font in examples/typst/doc.typ
    # LSP binaries themselves. The standalone uses the *user's* regular
    # ~/.config/Code/User/settings.json (we don't bake settings here), so
    # extensions look for their server binaries on PATH. Without these,
    # `rust-analyzer not found`, `nixd not found`, etc.
    rust-analyzer
    nixd
    alejandra
    statix
    deadnix
    basedpyright
    ruff
    terraform-ls
    tofu-ls
    ansible-language-server
    tinymist
    typstyle
    vtsls
    biome
  ];
  text = ''
    # tinymist (typst LSP) uses fontconfig to find fonts. On NixOS the
    # system fontconfig already covers DejaVu Sans; elsewhere we hand
    # tinymist an explicit search path so the typst preview pane isn't
    # blank because the document's declared font is missing.
    # Only prepend; using `:''${X:-}` leaves a trailing colon when X is unset,
    # which tinymist's clap parser rejects with `--font-path requires a value`.
    export TYPST_FONT_PATHS="${pkgs.dejavu_fonts}/share/fonts''${TYPST_FONT_PATHS:+:}''${TYPST_FONT_PATHS:-}"
    exec code "$@"
  '';
  meta = {
    description = "VSCode pre-baked with the ide-env extension set + toolchains";
    mainProgram = "code";
  };
}
