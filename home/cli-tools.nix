{ pkgs, ... }:
{
  home.packages = with pkgs; [
    # Search / nav (handy even on a fresh non-NixOS host where these
    # aren't in the system closure)
    ripgrep
    fd
    fzf

    # Git ergonomics
    lazygit       # full-screen TUI for branches/commits/staging
    delta         # syntax-highlighted, side-by-side `git diff`
    gh            # GitHub CLI (auth, PRs, issues)

    # Data wrangling
    jq            # JSON
    yq-go         # YAML (Go re-implementation; saner than the python `yq`)

    # HTTP
    httpie        # `http GET ...` — friendlier curl for API exploration

    # Misc
    tree          # directory tree printer
    bat           # `cat` with syntax highlighting + paging

    # PDF viewing — for the Typst/ox-typst export workflow and for editors
    # without an inline viewer (helix, zed). Emacs has pdf-tools, vscode has
    # tomoki1207.pdf; everyone else shells out to zathura.
    zathura       # Wayland-friendly, vim-keys, single-key keyboard nav
    poppler-utils # pdftotext / pdfinfo / pdfimages — CLI introspection
  ];
}
