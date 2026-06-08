# Standalone Emacs wrapper.
#
# Bakes the curated package layer (`packagesFn`) into the emacs binary, and
# baked the tree-sitter plumbing (`extraConfig`) into a default init.el that
# Emacs loads after $HOME/.emacs.d/init.el. That way the user's own init.el
# still runs and can override anything; the baked file just guarantees the
# grammar load-path and ts-mode remaps are set.
#
# If you don't want our default.el to load, run with `emacs -Q` (skips all
# init files) and source ${parts.package}/share/emacs/site-lisp/site-start.el
# yourself.
{ pkgs }:
let
  parts = import ../home/editors/emacs-parts.nix { inherit pkgs; };
  emacsWithPkgs = parts.package.pkgs.withPackages parts.packagesFn;
  defaultEl = pkgs.writeText "ide-env-default.el" parts.extraConfig;
in
pkgs.writeShellApplication {
  name = "emacs";
  # eglot spawns LSPs from absolute store paths, but those LSPs need their
  # own subprocess tools on PATH: rust-analyzer calls `cargo metadata`,
  # vtsls invokes `node`, ansible-language-server uses `python3`, etc.
  # Without these, the LSPs die with `os error 2` on the first request.
  runtimeInputs = with pkgs; [
    emacsWithPkgs
    rust-bin.stable.latest.default  # cargo, rustc, rustfmt, clippy
    nodejs_22                        # vtsls
    typst                            # `typst compile` from the typst-ts-mode after-save hook
    python3                          # ansible-language-server / basedpyright
    # No zathura — Emacs uses `pdf-tools` (in emacs-parts.nix's package layer)
    # to display the PDF inline; an external viewer would only duplicate that.
  ];
  text = ''
    # Explicit font search path for tinymist (typst LSP) — see
    # packages/vscode.nix for the rationale.
    # Only prepend; trailing colon makes tinymist's clap parser reject with
    # `--font-path requires a value`.
    export TYPST_FONT_PATHS="${pkgs.dejavu_fonts}/share/fonts''${TYPST_FONT_PATHS:+:}''${TYPST_FONT_PATHS:-}"
    # `--load` runs *after* the user's init.el, so personal config still wins.
    exec emacs --load ${defaultEl} "$@"
  '';
  meta = {
    description = "Emacs (pgtk) pre-baked with the ide-env package layer";
    mainProgram = "emacs";
  };
}
