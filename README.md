# ide-env

A reusable Home Manager configuration that provisions a complete IDE setup
on any Linux machine — five editors, four languages, infra/CLI tooling — all
declarative, all pinned, all swappable.

Built to be consumed two ways:

1. **Standalone** — `home-manager switch` on a fresh user account.
2. **As a flake input** — imported by another flake (e.g. a NixOS host) so
   the IDE config travels with the rest of the system.

Both modes use the same `./home` module tree.

---

## What's in the box

```
ide-env/
├── flake.nix              # entry point: inputs, mkPkgs, mkHome, presets, packages
├── home/
│   ├── default.nix        # top-level home module (sessionVars, imports)
│   ├── cli-tools.nix      # ripgrep/fd/fzf/lazygit/delta/gh/jq/yq/httpie/...
│   ├── editors/
│   │   ├── default.nix    # gates each editor on enabledEditors.<name>
│   │   ├── vscode.nix         # HM module — imports vscode-parts.nix
│   │   ├── vscode-parts.nix   # extension list + shared settings (data only)
│   │   ├── neovim.nix         # HM module — imports neovim-parts.nix
│   │   ├── neovim-parts.nix   # plugin list + init.lua string
│   │   ├── helix.nix          # HM module — imports helix-parts.nix
│   │   ├── helix-parts.nix    # settings + languages config
│   │   ├── zed.nix            # HM module — imports zed-parts.nix
│   │   ├── zed-parts.nix      # extensions + extraPackages + userSettings
│   │   ├── emacs.nix          # HM module — imports emacs-parts.nix
│   │   └── emacs-parts.nix    # emacs package + epkgs callback + extraConfig
│   ├── languages/
│   │   ├── default.nix
│   │   ├── javascript.nix # nodejs_22, pnpm, vtsls, biome, eslint, prettier, tailwind, ...
│   │   ├── rust.nix       # rust-overlay stable toolchain + sccache/mold/clang/lldb
│   │   ├── typst.nix      # typst, tinymist, typstyle
│   │   ├── nix.nix        # nixd, alejandra, statix, deadnix
│   │   ├── infra.nix      # ansible{,-lint,-language-server}, terraform, opentofu, terraform-ls, tofu-ls, tflint
│   │   └── python.nix     # python3 (also needed by ansible), basedpyright, ruff, uv
│   └── shared/
│       └── vscode-settings.nix   # userSettings + keybindings shared between editors
├── packages/              # standalone `nix run .#<editor>` outputs
│   ├── vscode.nix         # vscode-with-extensions (extensions baked)
│   ├── neovim.nix         # neovim wrapped with plugins + init.lua
│   ├── helix.nix          # helix wrapper, XDG_CONFIG_HOME isolated
│   ├── zed.nix            # zed wrapper, XDG_CONFIG_HOME isolated
│   └── emacs.nix          # emacs (pgtk) + package layer + ts plumbing
├── shells/                # nix develop entry points
│   ├── full.nix           # default — every LSP/formatter/linter, no editor
│   ├── javascript.nix     # per-language minimal shell
│   ├── rust.nix
│   └── typst.nix
└── examples/              # smoke-test files, one folder per supported language
    ├── javascript-typescript/   # ts + tsx + tailwind, package.json + biome
    ├── rust/                    # Cargo project with clippy bait
    ├── typst/                   # one .typ for live PDF preview
    ├── nix/                     # statix/deadnix bait
    ├── python/                  # pyproject.toml + script with ruff/basedpyright bait
    ├── ansible/                 # local playbook + ansible.cfg
    ├── terraform/               # local provider, no auth needed
    └── opentofu/                # same shape, with .opentofu/ marker
```

See [`examples/README.md`](examples/README.md) for the full smoke-test
recipe — what to open, what to expect, per editor.

Each `editors/<name>.nix` is a thin home-manager module that reads its data
from a sibling `<name>-parts.nix`. The same `<name>-parts.nix` is consumed by
`packages/<name>.nix` to build the standalone `nix run` derivation, so the
two paths can never drift.

Editors are gated by `lib.mkIf enabledEditors.<name>` (so turning one off
costs nothing in the build). The `languages/` modules and `cli-tools.nix`
are always imported — they're small, shared across editors, and useful as
a system baseline.

---

## Inputs (`flake.nix`)

| Input                              | Why it's needed                                                |
| ---------------------------------- | -------------------------------------------------------------- |
| `nixpkgs` (nixos-unstable)         | Everything. Tracks `nixos-unstable` for fresh language tools.  |
| `home-manager` (master)            | The module system being used.                                  |
| `rust-overlay`                     | `pkgs.rust-bin.stable.latest.default` — overrideable toolchain. |
| `nix-vscode-extensions`            | `pkgs.vscode-marketplace-universal.*` extension set.           |
| `emacs-overlay`                    | Richer ELPA/MELPA set + fresher Emacs builds.                  |

All sub-inputs `follow nixpkgs` to keep the closure single-versioned.

The `mkPkgs` helper applies the three overlays and an `allowUnfreePredicate`
that whitelists exactly the unfree packages we actually use:

- `vscode` itself
- `vscode-extension-vadimcn-vscode-lldb` (the LLDB DAP for Rust debugging)
- `terraform` (non-FOSS — `opentofu` is the open-source fork, also included)

The flake exposes two libraries:

```nix
lib.mkPkgs           = system: …;          # an overlaid nixpkgs for `system`
lib.mkHome           = { username, homeDirectory, system?, stateVersion?, editors? }: …;
lib.defaultEditors   = { vscode = true; neovim = true; helix = true; zed = true; emacs = true; };
lib.noEditors        = { vscode = false; …; };       # all-off baseline
lib.onlyEditor       = name: …;            # noEditors // { ${name} = true; }
lib.parseEditorList  = str: …;             # "vscode,neovim" → editors attrset, "" → null
```

…plus `homeConfigurations`:

- `generic` — all editors on, but honors `IDE_ENV_EDITORS=vscode,neovim` at
  eval time (with `--impure`).
- `vscode`, `neovim`, `helix`, `zed`, `emacs` — single-editor presets.

…and `packages.<system>.{vscode,neovim,helix,zed,emacs}` for standalone
`nix run` (no home-manager involved), and per-language `devShells`
(`nix develop .#rust`, etc.).

---

## Editor breakdown

### VSCode — `home/editors/vscode.nix`

Uses `pkgs.vscode` with a **pinned, immutable** extension set
(`mutableExtensionsDir = false`). Extensions come from
[`nix-vscode-extensions`](https://github.com/nix-community/nix-vscode-extensions),
which mirrors the public marketplace into Nix.

| Extension                              | Purpose                                       |
| -------------------------------------- | --------------------------------------------- |
| `vscodevim.vim`                        | Vim keybindings                               |
| `dbaeumer.vscode-eslint`               | ESLint (JS/TS linter)                         |
| `biomejs.biome`                        | Biome (formatter + linter, alternative to Prettier/ESLint in some projects) |
| `bradlc.vscode-tailwindcss`            | Tailwind class IntelliSense                   |
| `rust-lang.rust-analyzer`              | Rust LSP                                      |
| `vadimcn.vscode-lldb`                  | LLDB debugger (Rust/C++)                      |
| `tamasfe.even-better-toml`             | TOML LSP + formatter                          |
| `myriad-dreamin.tinymist`              | Typst LSP                                     |
| `jnoortheen.nix-ide`                   | Nix syntax + LSP wiring (uses `nixd`)         |
| `kamadorueda.alejandra`                | Nix formatter integration                     |
| `hashicorp.terraform`                  | Terraform/HCL LSP + commands                  |
| `redhat.ansible`                       | Ansible YAML LSP                              |
| `redhat.vscode-yaml`                   | Generic YAML LSP (schemas, completion)        |
| `tomoki1207.pdf`                       | Inline PDF preview (Typst/ox-typst output)    |
| `ms-python.python`                     | Core Python support (file association, debugger, REPL) |
| `detachhead.basedpyright`              | Python LSP (basedpyright, replaces bundled Pylance) |
| `charliermarsh.ruff`                   | Python format-on-save + lint via ruff         |

Settings live in `home/shared/vscode-settings.nix` and explicitly point each
LSP at the Nix-store binary (`nixd`, `terraform-ls`, `tinymist`, `rust-analyzer`,
`liblldb.so`, …) so VSCode never tries to download or upgrade them at runtime.
Format-on-save is on globally; per-language defaults route TS/TSX/JS to Biome
and Nix to Alejandra.

### Neovim — `home/editors/neovim.nix`

Uses **Neovim 0.11+ native LSP** (`vim.lsp.config` / `vim.lsp.enable`) instead
of an `nvim-lspconfig` wrapper. Each LSP is wired directly with the Nix-store
binary path:

- `vtsls` (LSP wrapper around VS Code's TypeScript extension)
- `rust_analyzer`
- `tinymist`
- `tailwindcss`
- `nixd`
- `terraformls`
- `tofuls` configured but not enabled by default, so OpenTofu projects can opt in without running two HCL LSPs
- `ansiblels`
- `basedpyright`

Plugins (all from `pkgs.vimPlugins`, no Lazy/Packer):

- `nvim-treesitter.withPlugins (p: [...])` — curated grammar set (bash, css, html, js, json, lua, markdown, nix, python, rust, toml, ts, tsx, typst, yaml, vim, vimdoc) for highlighting
- `nvim-treesitter-textobjects` — query-driven motions (`vif`/`vaf` inner/outer function, `vic`/`vac` class) on top of the grammars
- `nvim-lspconfig` — for the `lspconfig` API surface that some setups still expect
- `blink-cmp` — completion engine with a Rust fuzzy matcher (fast; replaces `nvim-cmp`)
- `conform-nvim` + `nvim-lint` — formatting and external linting (separate from LSP)
- `nvim-dap{,-ui,-virtual-text}` — DAP for Rust via `codelldb`
- `telescope-nvim`, `gitsigns-nvim`, `which-key-nvim` — UX basics
- `tokyonight-nvim` — colorscheme

Formatter wiring (via `conform.nvim`): Biome for JS/TS (incl. `.jsx`/`.tsx`), `rustfmt`, `typstyle`,
`alejandra`, `terraform_fmt`, `ruff_format` (+ `ruff_organize_imports`) for
Python. Format-on-save with a 2s timeout and LSP fallback. `nvim-lint` adds
`biomejs` + `eslint` for JS/TS family (.js/.jsx/.ts/.tsx), `ruff` for Python,
`statix` + `deadnix` for Nix, `tflint` for Terraform, and `ansible_lint` for
`yaml.ansible` — all triggered on `BufEnter` / `BufWritePost` / `InsertLeave`.

### Helix — `home/editors/helix.nix`

Declarative `languages.toml` equivalent. Each language gets a list of
`language-servers` plus `auto-format = true` where a formatter is available.

| Language          | Language servers                          | Formatter   |
| ----------------- | ----------------------------------------- | ----------- |
| TypeScript        | vtsls + eslint + biome                    | biome       |
| TSX               | vtsls + eslint + biome + tailwindcss-ls   | biome       |
| JavaScript        | vtsls + eslint + biome                    | biome       |
| JSX               | vtsls + eslint + biome + tailwindcss-ls   | biome       |
| Rust              | rust-analyzer (+ codelldb DAP)            | rustfmt     |
| Typst             | tinymist                        | typstyle    |
| Nix               | nixd                            | alejandra   |
| Terraform / HCL   | terraform-ls                    | terraform-ls (via `terraform fmt`) |
| OpenTofu / HCL    | tofu-ls installed; opt in per project | tofu fmt    |
| YAML (Ansible)    | ansible-language-server         | —           |
| Python            | basedpyright + ruff             | ruff format |

Theme: `tokyonight`, relative line numbers, soft wrap, inlay hints, LSP messages on.

### Zed — `home/editors/zed.nix`

Uses the upstream `programs.zed-editor` HM module. The extension list
(`extensions = [ "nix" "toml" "typst" "terraform" ]`) is what Zed pulls from
its own extension registry at runtime; the actual *binaries* those extensions
need (`nixd`, `terraform-ls`, `tofu-ls`, `basedpyright`, `ruff`, etc.) are provided by `extraPackages` so Zed
finds them on `$PATH` and never tries to fetch its own copy. Per-language
`language_servers` overrides are set so e.g. Nix uses `nixd` and not the
default `nil`.

`vim_mode = true`, format-on-save on, Tokyonight implied.

### Emacs — `home/editors/emacs.nix`

`programs.emacs` with a curated `extraPackages` set **and an opinionated
`default.el`** that wires every dev-env LSP through eglot, format-on-save
through apheleia, and statix/deadnix/tflint/ansible-lint/biome through
flycheck (the JS/TS lint path uses biome; eslint is used as a fallback
when an `.eslintrc.*` is present and `biome.json` is not).
Your own `~/.emacs.d/init.el` still runs first; the baked `default.el` only
fills in technical plumbing that has to happen *somewhere* (grammar
load-path, ts-mode remap, etc.).

Emacs binary: `emacs30-pgtk` (Wayland-native via PureGTK, picked from stock
nixpkgs — emacs-overlay is applied but not required for this build).

Packages provided (via `epkgs`):

| Group         | Packages                                                                          |
| ------------- | --------------------------------------------------------------------------------- |
| Completion    | `vertico`, `marginalia`, `orderless`, `corfu`, `cape`                             |
| UI            | `doom-modeline`, `ef-themes`, `all-the-icons`, `nerd-icons`, `which-key`          |
| Editing       | `magit`, `projectile`, `direnv`, `exec-path-from-shell`, `paredit`, `vterm`       |
| LSP / lint    | (`eglot` is built-in to Emacs 29+), `flycheck`, `apheleia` (format-on-save)       |
| PDF           | `pdf-tools` (in-buffer PDF viewer used by the typst compile-on-save hook)         |
| Org           | `org-roam`, `org-roam-ui`, `org-roam-ql`, `org-superstar`, `org-appear`           |
| Org exporters | `ox-typst`, `ox-gfm`                                                              |
| Major modes   | `nix-mode`, `nix-ts-mode`, `typst-ts-mode`, `rust-mode`, `markdown-mode`, `yaml-mode`, `dockerfile-mode`, `terraform-mode`, `ansible`, `ansible-doc`, `json-mode` |
| Tree-sitter   | `treesit-grammars.with-grammars`: nix, rust, ts, tsx, js, typst, bash, json, yaml, html, css, markdown, toml, elisp, hcl |

#### What `default.el` wires up

| Concern | Mechanism |
| --- | --- |
| Tree-sitter grammars | `treesit-extra-load-path` set to the bundled grammar store path |
| `.ts`, `.tsx`, `.jsx`, `.mjs`, `.cjs`, `.js` → ts-mode variants | explicit `auto-mode-alist` entries (built-in modes don't self-register at autoload time) |
| Path propagation when launched from GUI | `exec-path-from-shell-initialize` when `display-graphic-p` |
| Per-project shells | `direnv-mode` enabled at startup |
| eglot for every dev-env LSP | `eglot-server-programs` populated with `nixd`, `rust-analyzer`, `vtsls`, `tinymist`, `terraform-ls`, `basedpyright` — each pinned to its `/nix/store` path; `ansible-language-server` is registered conditionally on yaml hooks when `ansible.cfg` or `playbook.yml` is in the dominating directory |
| `eglot-ensure` hooks | `{nix,rust,typescript,tsx,js,typst,python}-ts-mode-hook`, `terraform-mode-hook` |
| Format-on-save (apheleia) | `alejandra` (nix), `biome` (JS/TS/TSX), `rustfmt`, `typstyle`, `ruff format` (python), `terraform fmt` |
| Nix linters as squiggles | `flycheck-define-checker` for `nix-statix` (stdin errfmt) and `nix-deadnix` (JSON parser); chained via `flycheck-add-next-checker` |
| Terraform & Ansible linters | `terraform-tflint-ide-env` (JSON parser) and `ansible-lint-ide-env` (parseable text); ansible-lint hook is conditional on `ansible.cfg`/`playbook.yml` in tree |
| Typst preview | `typst-ts-mode` after-save-hook runs `typst compile`, opens the PDF in a side window via `pdf-tools` with `auto-revert-mode` (no external viewer) |

#### What's still your job

- **Theme and keybindings.** Pick whatever you want from `ef-themes` or import another package; bind keys in your own `init.el`.
- **Org templates, capture, agenda.** `org-roam` is installed but not configured.
- **Default-editor wiring.** `services.emacs` runs as a daemon but
  `services.emacs.defaultEditor` is **not** set, because
  `programs.neovim.defaultEditor` already is and `home/default.nix` declares
  `EDITOR=nvim`. If you'd rather have emacs win, override in your own
  config:

  ```nix
  services.emacs.defaultEditor   = lib.mkForce true;
  programs.neovim.defaultEditor  = lib.mkForce false;
  ```

---

## Language modules

Each `languages/*.nix` declares `home.packages` and (where relevant) shell env
vars. They're plain home-manager modules, always imported.

### `javascript.nix`

`nodejs_22`, `pnpm`, `vtsls`, `typescript-language-server`, `biome`, `prettier`,
`eslint`, `tailwindcss-language-server`, `emmet-language-server`,
`vue-language-server`, `vscode-js-debug`.

Why two TS LSPs? `vtsls` is what every editor here actually uses;
`typescript-language-server` is included because some build tools and a few
Doom modules invoke it directly.

### `rust.nix`

`pkgs.rust-bin.stable.latest.default` with `rust-src`, `rust-analyzer`,
`clippy`, `rustfmt`, and two extra targets:

- `wasm32-unknown-unknown` — for web / WASM crates
- `x86_64-unknown-linux-musl` — for static-linked release binaries

Plus `bacon` (background test runner), `sccache` (compile cache),
`mold` (fast linker), `cargo-{watch,edit,nextest}`, `pkg-config`, `openssl`,
`clang`, `codelldb`.

Session env vars wire **sccache** as `RUSTC_WRAPPER` (caches all crate
compilations across projects), force Cargo to use **clang + mold** as the
linker on `x86_64-unknown-linux-gnu` (drop-in fast linker), and export
`CODELLDB_PATH` so DAP setups can locate the adapter binary.

### `typst.nix`

`typst` (compiler), `tinymist` (LSP), `typstyle` (formatter). Three packages,
covers the entire typst workflow.

### `nix.nix`

- `nixd` — modern LSP (evaluates the flake, gives real cross-reference)
- `alejandra` — formatter (referenced from neovim/vscode/zed/helix configs)
- `statix` — anti-pattern linter (`statix check`)
- `deadnix` — finds unused let-bindings / arguments

### `infra.nix`

- `ansible`, `ansible-lint`, `ansible-language-server`
- `terraform`, `opentofu`, `terraform-ls`, `tofu-ls`, `tflint`

Note: `terraform-ls` is HashiCorp's LSP for Terraform. OpenTofu has its own
official LSP, `tofu-ls`, and OpenTofu projects should prefer it when the editor
can be told which server to use. The generic editor defaults keep `terraform-ls`
for `*.tf` files to avoid running two HCL servers at once.

### `python.nix`

- `python3` — the interpreter, on `$PATH`. `pkgs.ansible` vendors its own
  Python internally, but Ansible playbooks delegating to localhost still
  look for a `python3` on the host's `$PATH` — without one,
  `ansible-playbook` fails with "python interpreter not found".
- `basedpyright` — LSP. Community fork of pyright with better Pylance
  feature parity and a more open governance model.
- `ruff` — formatter + linter (replaces black, isort, flake8, pylint).
  Wired as the default Python formatter in every editor.
- `uv` — fast Python package/env manager (replaces pip + venv + poetry
  for most workflows).

---

## CLI tools (`home/cli-tools.nix`)

| Tool       | Why                                                                  |
| ---------- | -------------------------------------------------------------------- |
| `ripgrep`  | The fast grep. Used by every editor's project-wide search.           |
| `fd`       | Fast `find`. Pairs with fzf/telescope.                               |
| `fzf`      | Fuzzy finder, plus the shell key-bindings.                           |
| `lazygit`  | TUI for `git` — branches, staging, rebases without leaving terminal. |
| `delta`    | Syntax-highlighted, side-by-side diff (drop-in `git diff` pager).    |
| `gh`       | GitHub CLI — `gh pr create`, `gh issue list`, OAuth login.           |
| `jq`       | JSON.                                                                 |
| `yq-go`    | YAML — Go re-implementation, more compatible than the Python `yq`.  |
| `httpie`   | `http GET https://...` — friendlier curl for poking APIs.            |
| `tree`     | Pretty directory tree.                                                |
| `bat`      | Syntax-highlighted `cat`, with a pager.                              |
| `zathura`  | Keyboard-driven PDF viewer (lightweight, vim-keys, mupdf backend; runs on both X11 and Wayland). |
| `poppler-utils` | `pdftotext`, `pdfinfo`, `pdfimages` — CLI PDF introspection.    |

These are at HM level so they're available even on hosts whose system layer
doesn't ship them (e.g. when the dev-env is dropped onto an Ubuntu account).
On the Alps `utm-vm` host most of these are *also* declared at the NixOS
system level — duplicate paths in the store are deduplicated, so the cost
is zero.

---

## PDF viewing

For the Typst / ox-typst export-and-preview workflow, every editor in here
has a way to open a PDF without leaving its window:

| Editor    | Mechanism                       | Notes                                                                                |
| --------- | ------------------------------- | ------------------------------------------------------------------------------------ |
| VSCode    | `tomoki1207.pdf` extension      | Inline preview tab next to the source. Picks up file changes when typst recompiles.  |
| Emacs     | `pdf-tools` (in `extraPackages`) | First open triggers `epdfinfo` build (cached after); use `auto-revert-mode` for reload-on-recompile. |
| Neovim    | Autocmd → external `zathura`    | `BufReadCmd *.pdf` launches `zathura` detached and wipes the (empty) buffer. Effectively `:edit foo.pdf` Just Works. |
| Helix     | External (no plugin system)     | `:sh zathura /path/to/file.pdf &` from the editor, or just `zathura foo.pdf` in a foot terminal. |
| Zed       | External (no PDF extension yet) | Same as helix — shell out to `zathura`.                                              |

The CLI `zathura` itself is in `cli-tools.nix` with the mupdf backend, so
it's available regardless of which editor is open. `poppler-utils` is
included alongside for `pdftotext` / `pdfinfo` / `pdfimages` — handy in
scripts and for sanity-checking exports.

## devShells (`shells/`)

The flake exposes four `devShells`:

| Shell                                | What's in it                                                             | Use when |
|--------------------------------------|--------------------------------------------------------------------------|----------|
| `default` / `full`                   | Every LSP, formatter, linter, language toolchain, and CLI tool the dev-env supports — **no editors**. Reuses the same package lists the home-manager modules install, so it can't drift. | `nix develop` for a one-off shell that lets you write code in any of the supported languages without committing to an editor install. |
| `javascript`                         | `nodejs_22`, `pnpm`, `vtsls`, `biome`, `prettier`, `eslint`, `tailwindcss-language-server`, `vscode-js-debug`. | Quick JS/TS project where you don't need Rust/Typst on PATH. |
| `rust`                               | Stable Rust toolchain + `cargo-*`, `sccache`, `mold`, `clang`, `codelldb`. | CI for a Rust crate, or an ephemeral shell on a host without HM. |
| `typst`                              | `typst`, `tinymist`, `typstyle`.                                         | Compiling a `.typ` doc without dragging in the rest. |

```sh
# In a fresh checkout / on a host without HM:
nix develop                            # full toolchain, banner shows what's loaded
nix develop .#rust                     # rust-only
IDE_ENV_QUIET=1 nix develop            # full but silent

# From another flake:
inputs.dev-env.devShells.${system}.full
```

The full shell sets the same session variables the HM Rust module sets
(`RUSTC_WRAPPER=sccache`, `CARGO_TARGET_X86_64_UNKNOWN_LINUX_GNU_LINKER=clang`,
`CARGO_TARGET_X86_64_UNKNOWN_LINUX_GNU_RUSTFLAGS=-C link-arg=-fuse-ld=mold`,
`CODELLDB_PATH=…`), so `cargo build` in any subdirectory benefits from the
cache + fast linker.

---

## Consuming the flake

You can pull the dev-env in three different ways depending on how much you
want it to touch your system:

| Path | Pulls | Touches your config | Use when |
|------|-------|---------------------|----------|
| **A1) Per-editor preset (HM)** | one editor + all languages + cli-tools | manages `~/.config/<editor>/` for that editor | you want one editor fully wired, declaratively |
| **A2) `generic` HM with `IDE_ENV_EDITORS`** | the editors you list + all languages + cli-tools | manages `~/.config/<editor>/` for each listed | you want a subset, picked at eval time without editing the flake |
| **A3) `generic` HM, default** | all five editors + all languages + cli-tools | manages all five editor configs | you want everything (legacy / "give me the demo") |
| **B) Standalone packages (`nix run`)** | one editor binary, settings dir isolated under `XDG_CONFIG_HOME/ide-env-<editor>` | does **not** touch `~/.config/<editor>/` | you want to try one editor without committing to HM |
| **C) As a NixOS module** | whatever the consuming host enables | host-managed | you're already on NixOS and want it in your system config |

### A1) Per-editor preset via home-manager

The flake exposes one preset per editor. Each one turns on exactly that editor
and leaves the other four off. All languages (JS/TS, Rust, Typst, Nix, infra)
and CLI tools are installed in every preset — that's the project's contract.

```sh
# Pick one:
home-manager switch --flake github:alp081/ide-env#vscode --impure
home-manager switch --flake github:alp081/ide-env#neovim --impure
home-manager switch --flake github:alp081/ide-env#helix  --impure
home-manager switch --flake github:alp081/ide-env#zed    --impure
home-manager switch --flake github:alp081/ide-env#emacs  --impure
```

`--impure` is required because the preset reads `USER` / `HOME` / `NIX_SYSTEM`
from the caller's shell at eval time. On x86_64 you can omit `NIX_SYSTEM` —
it defaults to `builtins.currentSystem`.

### A2) `generic` HM with `IDE_ENV_EDITORS`

Same effect as A1 but at eval time via env var. Useful for combinations the
single-editor presets don't cover (e.g. vscode + neovim):

```sh
IDE_ENV_EDITORS=vscode,neovim \
  home-manager switch --flake github:alp081/ide-env#generic --impure
```

Unknown names are silently ignored. An unset / empty `IDE_ENV_EDITORS` falls
back to the legacy behavior (all editors on — that's A3).

### A3) `generic` HM, all editors on

```sh
home-manager switch --flake github:alp081/ide-env#generic --impure
```

Same as the preset paths but pulls every editor. Big closure.

### Pinning your own profile

For the standalone HM paths above, you don't have to use the prebuilt
presets — you can also call `mkHome` yourself in your dotfiles flake:

```nix
homeConfigurations.alice = inputs.dev-env.lib.mkHome {
  username      = "alice";
  homeDirectory = "/home/alice";
  system        = "x86_64-linux";
  editors = {
    vscode = true;
    neovim = true;
    helix  = true;
    zed    = true;
    emacs  = false;  # skip the heaviest closure if not used
  };
};
```

Helpers exposed in `lib`:

| Helper | What it does |
|--------|--------------|
| `mkHome { … }` | Build a `homeManagerConfiguration` with the dev-env modules. |
| `mkPkgs system` | Build a `nixpkgs` instance with the three overlays + unfree allowlist applied. |
| `defaultEditors` | `{ vscode = true; neovim = true; …; emacs = true; }` — all on. |
| `noEditors` | All-off; useful as a base for `noEditors // { foo = true; }`. |
| `onlyEditor "vscode"` | `noEditors` with one entry flipped on. |
| `parseEditorList "a,b"` | Parse a comma-separated list into the `editors` shape. Returns `null` for `""`. |

### B) Standalone packages — `nix run`, no home-manager

For when you want to try one editor without letting home-manager rewrite any
of your config. Each package bakes the dev-env's extensions / plugins /
LSP wiring into the binary; runtime config lives under
`$XDG_CONFIG_HOME/ide-env-<editor>` (so your own `~/.config/<editor>/` is
untouched).

```sh
nix run github:alp081/ide-env#vscode   # vscode + extensions + settings baked
nix run github:alp081/ide-env#neovim   # neovim + plugins + init.lua baked
nix run github:alp081/ide-env#helix    # helix + config.toml + languages.toml baked
nix run github:alp081/ide-env#zed      # zed + settings.json baked, extensions fetched at runtime
nix run github:alp081/ide-env#emacs    # emacs (pgtk) + package layer + ts plumbing baked
```

What each standalone covers — and what it does **not**:

| Editor | Baked in | Not baked (still your job) |
|--------|----------|----------------------------|
| `vscode` | Extension set (`vscode-with-extensions`) + `settings.json` + `keybindings.json` seeded into `$XDG_CONFIG_HOME/ide-env-vscode/User/` on first launch (LSP paths pinned to the Nix store); launched with `--user-data-dir` so your normal `~/.config/Code/` is untouched | Personal preferences past first launch — edit the seeded `settings.json` in-place (persists across launches; delete it to re-seed) |
| `neovim` | Plugins + the full `init.lua` (LSP wiring included) | Personal customizations — drop them in `~/.config/nvim/after/plugin/*.lua`, loaded after the baked init |
| `helix` | `config.toml` + `languages.toml` via `XDG_CONFIG_HOME` | None — but if you want to override, set `XDG_CONFIG_HOME` yourself before invocation |
| `zed` | `settings.json` via `XDG_CONFIG_HOME`; sets `ZED_ALLOW_EMULATED_GPU=1` and `LIBGL_DRIVERS_PATH=/run/opengl-driver/lib/dri` (when on NixOS) so headless / VM contexts work | Zed extensions (`nix`, `toml`, `typst`, `terraform`) are fetched from Zed's own registry on first launch — needs network |
| `emacs` | Curated package layer + tree-sitter plumbing in a `default.el` loaded after `init.el` | Your `init.el` (theme, keybindings, eglot registrations, org templates). User init still wins because `--load` runs after it |

You can also `nix profile install github:alp081/ide-env#vscode` if you want it
on your `$PATH` persistently.

### C) As a NixOS module — wired into a host

This is how `Alps/hosts/utm-vm-dev-env` consumes it. The relevant pieces in
`Alps/flake.nix`:

```nix
inputs.dev-env = {
  url = "path:/Users/alp/Documents/ide-env";
  inputs.nixpkgs.follows                = "nixpkgs";
  inputs.home-manager.follows           = "home-manager";
  inputs.rust-overlay.follows           = "rust-overlay";
  inputs.nix-vscode-extensions.follows  = "nix-vscode-extensions";
  inputs.emacs-overlay.follows          = "emacs-overlay";
};
```

Inside the NixOS configuration:

```nix
nixpkgs.overlays = [
  rust-overlay.overlays.default
  nix-vscode-extensions.overlays.default
  emacs-overlay.overlays.default
];

home-manager.useGlobalPkgs   = true;
home-manager.useUserPackages = true;
home-manager.extraSpecialArgs = {
  inherit inputs;
  enabledEditors = {
    vscode = true;
    neovim = true;
    helix  = true;
    zed    = true;
    emacs  = true;
  };
};
home-manager.users.alp = {
  imports = [
    "${inputs.dev-env}/home"
    # ...your own desktop / WM modules
  ];
  home.username      = "alp";
  home.homeDirectory = "/home/alp";
  home.stateVersion  = "26.05";
};
```

Key gotchas in this wiring:

1. **You apply the three overlays** in the consumer (the dev-env flake's own
   `mkPkgs` is bypassed when used as a module). Missing `emacs-overlay` shows
   up as "attribute `emacs30-pgtk` missing".
2. **You pass `inputs` and `enabledEditors`** through
   `home-manager.extraSpecialArgs` because the dev-env home modules read both
   from their function arguments.

---

## What's intentionally *not* in here

- **Shell config** (zsh, starship, oh-my-zsh, …). These vary per user and
  conflict with whatever your distro's defaults are. Configure your shell in
  your dotfiles layer.
- **Git user identity** (`programs.git.userName/userEmail`). Same reasoning.
- **Window manager / desktop session.** This flake is editor + tooling only.
  The Alps `hm/vm-desktop.nix` module is an example of the desktop layer
  living separately.
- **Secrets** (sops-nix, agenix). Out of scope.
- **Code-server / cloud IDEs.** Mentioned as an intentional omission in the
  original brief; haven't been needed.

## When you change a module

The flake input is path-locked by content hash. After editing anything in
`ide-env/`, the consumer must re-lock:

```sh
nix flake update dev-env
```

For the standalone `git+file://` consumption: the file must also be
`git add`-ed before Nix sees it (Nix only reads tracked files for git
sources).

## Verifying the build

Quickest smoke test — eval the system / home closure without realising:

```sh
# Standalone — generic profile:
NIX_SYSTEM=aarch64-linux nix build --impure \
  .#homeConfigurations.generic.activationPackage

# Standalone — single-editor preset:
NIX_SYSTEM=aarch64-linux nix build --impure \
  .#homeConfigurations.vscode.activationPackage

# Standalone editor package (no HM):
nix build .#packages.x86_64-linux.vscode

# Check every output evaluates, on both supported systems:
nix flake check --no-build --all-systems

# Via a NixOS host (Alps example):
nix build .#nixosConfigurations.utm-vm-dev-env.config.system.build.toplevel
```

If the emacs build complains about missing tree-sitter grammars at runtime,
verify `treesit-extra-load-path` matches the store path in the derivation
(the path is regenerated on every change to the grammar list).
