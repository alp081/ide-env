{ pkgs }:
pkgs.mkShell {
  packages = with pkgs; [
    nodejs_22
    pnpm
    vtsls
    typescript-language-server
    biome
    tailwindcss-language-server
    vscode-js-debug
  ];
}
