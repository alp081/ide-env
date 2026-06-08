{ pkgs, ... }:
{
  home.packages = with pkgs; [
    nodejs_22
    pnpm
    vtsls
    typescript-language-server
    biome
    prettier
    eslint
    tailwindcss-language-server
    emmet-language-server
    vue-language-server
    vscode-js-debug
  ];
}
