{ pkgs, lib, enabledEditors, ... }:
let
  parts = import ./vscode-parts.nix { inherit pkgs; };
in
{
  config = lib.mkIf enabledEditors.vscode {
    programs.vscode = {
      enable = true;
      package = pkgs.vscode;
      mutableExtensionsDir = false;

      profiles.default = {
        inherit (parts) extensions userSettings keybindings;
      };
    };
  };
}
