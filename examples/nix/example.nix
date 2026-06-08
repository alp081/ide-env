# Open in any editor with nixd configured. Tests:
#   - nixd: hover, completion, jump-to-definition on `pkgs.lib.*`
#   - alejandra: format-on-save (heavy reflow — by design)
#   - statix: flags the repeated `home.<key>` writes below — three
#     consecutive `home.x = ...` calls can be collapsed to one
#     `home = { x = ...; y = ...; z = ...; }`
#   - deadnix: flags the unused `unusedArg` parameter
{
  pkgs,
  lib,
  unusedArg, # statix/deadnix should flag this: never referenced.
  ...
}: let
  # statix should suggest inlining this single-use binding.
  greeting = "Hello, Nix!";
in {
  config = {
    home.packages = with pkgs; [
      ripgrep
      fd
    ];

    home.sessionVariables = {
      GREETING = greeting;
    };

    # A small lib.* expression to exercise nixd's evaluator:
    home.activation.printHello = lib.mkAfter ''
      echo "${greeting}"
    '';
  };
}
