{ pkgs, lib, enabledEditors, ... }:
let
  parts = import ./zed-parts.nix { inherit pkgs; };
in
{
  config = lib.mkIf enabledEditors.zed {
    programs.zed-editor = {
      enable = true;
      package = pkgs.zed-editor;
      mutableUserSettings = true;
      inherit (parts) extensions extraPackages userSettings;
    };
  };
}
