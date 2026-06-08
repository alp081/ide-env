{ lib, enabledEditors, ... }:
{
  imports = [
    ./vscode.nix
    ./neovim.nix
    ./helix.nix
    ./zed.nix
  ] ++ lib.optionals enabledEditors.emacs [ ./emacs.nix ];
}
