# Standalone Zed wrapper.
#
# Same logic as the Helix wrapper: Zed's LSP wiring lives in its settings.json,
# so we bake it into the /nix/store and point Zed at it via XDG_CONFIG_HOME.
# extraPackages (vtsls, rust-analyzer, …) go on PATH the same way they do
# under home-manager.
#
# Note: Zed extensions listed in zed-parts.nix (`nix`, `toml`, `typst`,
# `terraform`) are fetched at runtime from Zed's own registry — Nix has no
# control over that bit. First launch will go online.
{ pkgs }:
let
  parts = import ../home/editors/zed-parts.nix { inherit pkgs; };

  settingsFile = pkgs.writeText "zed-settings.json"
    (builtins.toJSON parts.userSettings);
in
pkgs.writeShellApplication {
  name = "zeditor";
  runtimeInputs = parts.extraPackages ++ [ pkgs.coreutils pkgs.zed-editor ];
  text = ''
    # Zed refuses to start on an emulated GPU by default. Mirror the Alps
    # utm-vm pattern (hosts/utm-vm/configuration.nix in the user's NixOS
    # repo) so the standalone path works in headless/VM contexts too.
    # The flag is permissive — no effect when a real GPU is present.
    export ZED_ALLOW_EMULATED_GPU="''${ZED_ALLOW_EMULATED_GPU:-1}"

    # Help Mesa find the DRI driver on NixOS hosts. Only set if the
    # caller hasn't already set it and the standard NixOS path exists,
    # so we don't lie to Mesa on non-NixOS distros.
    if [ -z "''${LIBGL_DRIVERS_PATH:-}" ] && [ -d /run/opengl-driver/lib/dri ]; then
      export LIBGL_DRIVERS_PATH=/run/opengl-driver/lib/dri
    fi

    # Explicit font search path for tinymist (typst LSP) — see
    # packages/vscode.nix for the rationale.
    # Only prepend; trailing colon makes tinymist's clap parser reject with
    # `--font-path requires a value`.
    export TYPST_FONT_PATHS="${pkgs.dejavu_fonts}/share/fonts''${TYPST_FONT_PATHS:+:}''${TYPST_FONT_PATHS:-}"

    config_root="''${IDE_ENV_ZED_CONFIG_HOME:-''${XDG_CONFIG_HOME:-$HOME/.config}/ide-env-zed}"
    mkdir -p "$config_root/zed"
    cp "${settingsFile}" "$config_root/zed/settings.json"
    chmod u+w "$config_root/zed/settings.json"

    exec env XDG_CONFIG_HOME="$config_root" \
             TYPST_FONT_PATHS="$TYPST_FONT_PATHS" \
             "${pkgs.zed-editor}/bin/zeditor" "$@"
  '';
  meta = {
    description = "Zed pre-baked with the ide-env LSP wiring";
    mainProgram = "zeditor";
  };
}
