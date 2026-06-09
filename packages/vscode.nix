# Standalone VSCode wrapper with the dev-env extension set + settings baked in.
#
# Settings are seeded into an isolated --user-data-dir at first launch:
# $XDG_CONFIG_HOME/ide-env-vscode/. This pins each LSP (rust-analyzer, nixd,
# tinymist, terraform-ls, ansible-language-server, basedpyright) to its
# Nix-store binary so the standalone works out of the box, without touching
# the user's regular ~/.config/Code/.
#
# The settings file is seeded only if absent, so user tweaks persist across
# launches. Delete $XDG_CONFIG_HOME/ide-env-vscode/User/settings.json to
# re-seed.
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
  shared = import ../home/shared/vscode-settings.nix { inherit pkgs; };
  vscodeWithExts = pkgs.vscode-with-extensions.override {
    vscode = pkgs.vscode;
    vscodeExtensions = parts.extensions;
  };
  settingsJson = pkgs.writeText "ide-env-vscode-settings.json"
    (builtins.toJSON shared.userSettings);
  keybindingsJson = pkgs.writeText "ide-env-vscode-keybindings.json"
    (builtins.toJSON shared.keybindings);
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
    # LSP binaries themselves. The seeded settings.json points each extension
    # at its Nix-store path explicitly, but we keep these on PATH so a user
    # who wipes settings.json still has working `rust-analyzer`, `nixd`, etc.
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
    # Isolated user-data dir so the dev-env's config never touches the
    # apprentice's normal VSCode profile.
    DATA_DIR="''${XDG_CONFIG_HOME:-$HOME/.config}/ide-env-vscode"
    mkdir -p "$DATA_DIR/User"

    # Seed settings (don't overwrite — user tweaks persist across launches).
    if [ ! -e "$DATA_DIR/User/settings.json" ]; then
      install -m 0644 ${settingsJson} "$DATA_DIR/User/settings.json"
    fi
    if [ ! -e "$DATA_DIR/User/keybindings.json" ]; then
      install -m 0644 ${keybindingsJson} "$DATA_DIR/User/keybindings.json"
    fi

    # tinymist (typst LSP) uses fontconfig to find fonts. On NixOS the
    # system fontconfig already covers DejaVu Sans; elsewhere we hand
    # tinymist an explicit search path so the typst preview pane isn't
    # blank because the document's declared font is missing.
    # Only prepend; using `:''${X:-}` leaves a trailing colon when X is unset,
    # which tinymist's clap parser rejects with `--font-path requires a value`.
    export TYPST_FONT_PATHS="${pkgs.dejavu_fonts}/share/fonts''${TYPST_FONT_PATHS:+:}''${TYPST_FONT_PATHS:-}"
    exec code --user-data-dir="$DATA_DIR" "$@"
  '';
  meta = {
    description = "VSCode pre-baked with the ide-env extension set + settings + toolchains";
    mainProgram = "code";
  };
}
