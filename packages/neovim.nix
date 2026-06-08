# Standalone Neovim wrapper with the dev-env plugin set AND init.lua baked in.
#
# Unlike the VSCode standalone (which leaves settings to the user), Neovim's
# init.lua here IS the wiring — it points every LSP, formatter, and DAP at a
# concrete /nix/store path. Without it, the plugins are inert. So we bake both.
#
# If you want to layer your own personal config on top, write your own
# ~/.config/nvim/after/plugin/*.lua (or whatever) — Neovim's stock load order
# will source it after our baked init.lua.
{ pkgs }:
let
  parts = import ../home/editors/neovim-parts.nix { inherit pkgs; };

  neovimConfigured = pkgs.neovim.override {
    configure = {
      customRC = ''
        lua << EOF
        ${parts.initLua}
        EOF
      '';
      packages.ide-env = {
        start = parts.plugins;
      };
    };
  };
in
pkgs.symlinkJoin {
  name = "ide-env-neovim";
  paths = [ neovimConfigured ];
  nativeBuildInputs = [ pkgs.makeWrapper ];
  postBuild = ''
    wrapProgram "$out/bin/nvim" \
      --prefix PATH : "${pkgs.lib.makeBinPath parts.runtimeTools}"
  '';
  meta = {
    description = "Neovim pre-baked with the ide-env plugins + LSP wiring";
    mainProgram = "nvim";
  };
}
