# Standalone Helix wrapper.
#
# Helix has no "extensions" layer separate from its config — the LSP wiring
# IS the languages.toml. So we bake config.toml + languages.toml into the
# /nix/store and point Helix at them via XDG_CONFIG_HOME.
#
# The baked configs live read-only in /nix/store. Helix writes runtime state
# under XDG_CACHE_HOME / XDG_DATA_HOME, not XDG_CONFIG_HOME, so read-only is
# fine. Subprocesses (LSPs, formatters) inherit XDG_CONFIG_HOME — that's
# almost always harmless (they key off project files, not XDG).
{ pkgs }:
let
  parts = import ../home/editors/helix-parts.nix { inherit pkgs; };
  tomlFmt = pkgs.formats.toml { };

  configFile = tomlFmt.generate "config.toml" parts.settings;
  languagesFile = tomlFmt.generate "languages.toml" parts.languages;

  configDir = pkgs.linkFarm "ide-env-helix-config" [
    { name = "helix/config.toml"; path = configFile; }
    { name = "helix/languages.toml"; path = languagesFile; }
  ];
in
pkgs.writeShellApplication {
  name = "hx";
  # Helix's languages.toml uses absolute store paths for every LSP, so the
  # LSPs themselves don't need to be on PATH. But the LSPs spawn their own
  # subprocesses — rust-analyzer calls `cargo metadata`, vtsls invokes
  # `node`, tinymist shells out to `typst`, etc. Those subprocesses must be
  # discoverable on PATH, otherwise the LSP dies on first request with a
  # cryptic `os error 2`. Mirror the toolchain set the Neovim / Zed
  # standalone wrappers already ship.
  runtimeInputs = with pkgs; [
    helix
    rust-bin.stable.latest.default  # cargo, rustc, rustfmt, clippy for rust-analyzer
    nodejs_22                        # for vtsls
    typst                            # `typst watch` for the example PDF workflow
    zathura                          # PDF viewer that auto-reloads on file change
    python3                          # for ansible-language-server / basedpyright
  ];
  text = ''
    # Explicit font search path for tinymist (typst LSP) — see
    # packages/vscode.nix for the rationale.
    # Only prepend; trailing colon makes tinymist's clap parser reject with
    # `--font-path requires a value`.
    export TYPST_FONT_PATHS="${pkgs.dejavu_fonts}/share/fonts''${TYPST_FONT_PATHS:+:}''${TYPST_FONT_PATHS:-}"
    exec env XDG_CONFIG_HOME="${configDir}" TYPST_FONT_PATHS="$TYPST_FONT_PATHS" hx "$@"
  '';
  meta = {
    description = "Helix pre-baked with the ide-env LSP wiring";
    mainProgram = "hx";
  };
}
