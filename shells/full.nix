# `nix develop` (or `nix develop .#full`) — the full ide-env toolchain in
# a shell, *without* installing any editor.
#
# Reaches into the home-manager modules under home/languages/ and
# home/cli-tools.nix, harvests their `home.packages` and
# `home.sessionVariables`, and serves them via `mkShell`. That way this
# shell can't drift from what the HM paths install — there's a single
# source of truth.
#
# Editors are *not* included on purpose. Use one of:
#   - `home-manager switch --flake .#<editor> --impure`
#   - `nix run .#<editor>`
# if you want a configured editor on top.
{ pkgs }:
let
  inherit (pkgs) lib;

  # The HM modules use the `{ pkgs, ... }: ...` shape so they happily
  # accept being called with just `pkgs` (extra HM args like `config`,
  # `osConfig`, `lib` are simply not referenced).
  importModule = path: import path { inherit pkgs; };

  modules = map importModule [
    ../home/languages/javascript.nix
    ../home/languages/rust.nix
    ../home/languages/typst.nix
    ../home/languages/nix.nix
    ../home/languages/infra.nix
    ../home/languages/python.nix
    ../home/cli-tools.nix
  ];

  allPackages = lib.concatMap (m: m.home.packages or [ ]) modules;
  allEnv = lib.foldl' (acc: m: acc // (m.home.sessionVariables or { })) { } modules;

  envExports = lib.concatStringsSep "\n"
    (lib.mapAttrsToList (k: v: "export ${k}=${lib.escapeShellArg v}") allEnv);
in
pkgs.mkShell {
  name = "ide-env-full";
  packages = allPackages;

  shellHook = ''
    ${envExports}

    if [ -z "''${IDE_ENV_QUIET:-}" ]; then
      echo "ide-env full toolchain ready (${toString (builtins.length allPackages)} packages on PATH)"
      echo "  · LSPs       : rust-analyzer · vtsls · tinymist · nixd · terraform-ls · tofu-ls · ansible-language-server · basedpyright · tailwindcss-language-server"
      echo "  · Formatters : rustfmt · biome · alejandra · typstyle · ruff · 'terraform fmt' · 'tofu fmt'"
      echo "  · Linters    : clippy · eslint · biome · statix · deadnix · tflint · ansible-lint · ruff"
      echo "  · CLI extras : ripgrep · fd · fzf · lazygit · delta · gh · jq · yq-go · bat · zathura · ..."
      echo "  · No editors : use 'home-manager switch --flake .#<editor> --impure' or 'nix run .#<editor>'"
      echo "  (set IDE_ENV_QUIET=1 to silence this banner)"
    fi
  '';
}
