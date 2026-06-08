{ pkgs, lib, enabledEditors, ... }:
let
  parts = import ./helix-parts.nix { inherit pkgs; };
in
{
  config = lib.mkIf enabledEditors.helix {
    programs.helix = {
      enable = true;
      package = pkgs.helix;
      inherit (parts) settings languages;
    };
  };
}
