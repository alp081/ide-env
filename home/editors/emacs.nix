{ pkgs, lib, enabledEditors, ... }:
let
  parts = import ./emacs-parts.nix { inherit pkgs; };
in
{
  config = lib.mkIf enabledEditors.emacs {
    # PureGTK build — Wayland-native, no XWayland needed.
    programs.emacs = {
      enable = true;
      package = parts.package;

      # Vanilla Emacs + use-package style: pkgs provides the binaries and
      # ELPA/MELPA packages, and the user's ~/.emacs.d/init.el wires them
      # together. We deliberately do NOT ship an init.el — bring your own.
      extraPackages = parts.packagesFn;

      extraConfig = parts.extraConfig;
    };

    # Background daemon + `emacsclient` available. We don't claim
    # `defaultEditor = true` because neovim already does (via
    # programs.neovim.defaultEditor) and `home/default.nix` sets
    # `EDITOR = "nvim"` explicitly — picking emacs here would conflict.
    # If you'd rather have emacs as $EDITOR, override in your own
    # config: `services.emacs.defaultEditor = lib.mkForce true;` and
    # `programs.neovim.defaultEditor = lib.mkForce false;`.
    services.emacs = {
      enable = true;
      client.enable = true;
    };
  };
}
