# Source-of-truth policy for VSCode extension provenance:
#
#   1. Default: `pkgs.vscode-marketplace-universal.<publisher>.<name>` (alias
#      `ext` below). This is the nix-vscode-extensions overlay's universal
#      (platform-independent) build, refreshed daily upstream — use it
#      whenever it works.
#
#   2. Fallback A — `pkgs.vscode-marketplace.<publisher>.<name>`: the same
#      overlay but the per-platform build. Switch to this when the universal
#      package is the older / pre-bundled-binary release (e.g. an extension
#      that ships per-platform binaries newer than its universal tarball).
#
#   3. Fallback B — `pkgs.vscode-extensions.<publisher>.<name>`: the
#      nixpkgs-maintained extension. Switch to this when both marketplace
#      builds are stuck at a version that breaks against the dev-env's
#      bundled binary (e.g. LSP client/server protocol skew).
#
# Current exceptions to (1), each with a one-line "why" in the diff:
#   * hashicorp.terraform        → vscode-extensions  (marketplace build crashes installPhase)
#   * charliermarsh.ruff         → vscode-marketplace (universal is pre-bundled-binary)
#   * myriad-dreamin.tinymist    → vscode-extensions  (universal is 0.13.x, server is 0.14.x)
{ pkgs }:
let
  ext = pkgs.vscode-marketplace-universal;
  shared = import ../shared/vscode-settings.nix { inherit pkgs; };
in
{
  # Pinned, immutable extension set. Used both by the home-manager module
  # (home/editors/vscode.nix) and by the standalone package
  # (packages/vscode.nix) so the two paths can never drift.
  extensions = [
    ext.vscodevim.vim
    ext.dbaeumer.vscode-eslint
    ext.biomejs.biome
    ext.bradlc.vscode-tailwindcss
    ext.rust-lang.rust-analyzer
    ext.vadimcn.vscode-lldb
    ext.tamasfe.even-better-toml
    # The nix-vscode-extensions overlay carries tinymist 0.13.39, which speaks
    # an older LSP protocol than the tinymist 0.14.x server we ship from
    # nixpkgs. The mismatch makes the server crash on init with EPIPE on the
    # first message. Use the nixpkgs-maintained extension (0.14.x) so client
    # and server are on the same minor.
    pkgs.vscode-extensions.myriad-dreamin.tinymist
    ext.jnoortheen.nix-ide
    ext.kamadorueda.alejandra
    # `hashicorp.terraform` v2.19.0 from the marketplace overlay (nix-vscode-
    # extensions) crashes its own installPhase (jq error parsing package.json,
    # see upstream issue tracker). Use the nixpkgs-maintained build instead —
    # it's a newer version (2.39+) on a hand-rolled, tested build pipeline.
    pkgs.vscode-extensions.hashicorp.terraform
    ext.redhat.ansible
    ext.redhat.vscode-yaml
    ext.tomoki1207.pdf

    # Python: ms-python.python for the file association + debugger UI,
    # detachhead.basedpyright replaces the bundled Pylance with the OSS
    # basedpyright fork, charliermarsh.ruff drives format-on-save.
    ext.ms-python.python
    ext.detachhead.basedpyright
    # The "universal" marketplace only carries ruff 2022.0.6 (pre-bundled-
    # binary); newer releases ship per-platform builds. Pull from the
    # platform-specific set so we get a current version that the nixpkgs
    # `bundled/libs/bin/ruff` replacement step can actually patch.
    pkgs.vscode-marketplace.charliermarsh.ruff
  ];

  inherit (shared) userSettings keybindings;
}
