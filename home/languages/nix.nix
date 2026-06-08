{ pkgs, ... }:
{
  home.packages = with pkgs; [
    nixd        # LSP server (modern, evaluation-aware)
    alejandra   # opinionated formatter, referenced by neovim/vscode configs
    statix      # lints (anti-patterns, dead bindings, etc.)
    deadnix     # finds unused let-bindings / function args
  ];
}
