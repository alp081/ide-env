{ pkgs, lib, enabledEditors, ... }:
let
  parts = import ./neovim-parts.nix { inherit pkgs; };
in
{
  config = lib.mkIf enabledEditors.neovim {
    programs.neovim = {
      enable = true;
      defaultEditor = true;
      viAlias = true;
      vimAlias = true;
      vimdiffAlias = true;

      inherit (parts) plugins;
      initLua = parts.initLua;
    };
  };
}
