# Examples

Minimal, opinionated projects — one per language supported by `ide-env`.
Open any file in any editor and the relevant LSP / linter / formatter
should kick in immediately. Most files also contain a deliberate
"issue" so you can see the diagnostic surface live.

> Nothing here is meant to be *runnable* without first installing the
> language toolchain (Cargo for Rust, etc.) which the dev-env already
> provides. You don't need to run anything to test the IDE features —
> just opening the file is enough for LSP/lint/format to wake up.

## How to use

Pick the language and editor you want to test, open the file from the
project root so the LSP finds its anchor (`Cargo.toml`, `package.json`,
`pyproject.toml`, `ansible.cfg`, …):

```sh
cd examples/rust && code .          # or `hx src/main.rs`, `nvim src/main.rs`, …
cd examples/python && code .
cd examples/ansible && code .
# etc.
```

Each subdirectory's root file already includes a comment block calling
out what to check.

## What each folder demonstrates

| Folder                         | LSP                       | Formatter        | Linter           | Specific demo |
|--------------------------------|---------------------------|------------------|------------------|---------------|
| [`typst/`](typst/)             | `tinymist`                | `typstyle`       | —                | `typst watch` + `zathura` workflow, math, code blocks |
| [`nix/`](nix/)                 | `nixd`                    | `alejandra`      | `statix`/`deadnix` | inline-able let, unused arg |
| [`python/`](python/)           | `basedpyright`            | `ruff format`    | `ruff`           | unused import + type mismatch |
| [`rust/`](rust/)               | `rust-analyzer`           | `rustfmt`        | `clippy`         | redundant clone, breakpoint-friendly |
| [`javascript-typescript/`](javascript-typescript/) | `vtsls` + `tailwindcss-language-server` | `biome` | `biome`/`eslint` | TS + TSX with Tailwind classes |
| [`ansible/`](ansible/)         | `ansible-language-server` | —                | `ansible-lint`   | local playbook (exercises `python3` on PATH) |
| [`terraform/`](terraform/)     | `terraform-ls`            | `terraform fmt`  | `tflint`         | local provider, no auth needed |
| [`opentofu/`](opentofu/)       | `tofu-ls` (via project marker) | `tofu fmt`  | `tflint`         | same shape as terraform/, with `.opentofu/` |

## Quick smoke tests per editor

The features below should "just work" with any of the five editors. If
one breaks, the editor's wiring (in `home/editors/<name>-parts.nix` or
`home/shared/vscode-settings.nix`) is where to look.

### Hover & go-to-definition

- Open [`rust/src/main.rs`](rust/src/main.rs), put the cursor on
  `sum_of_doubles`, hover → should show `fn sum_of_doubles(nums: &[i32]) -> i32`.
- Same on [`python/script.py`](python/script.py) over `describe` → should
  show its full signature with type annotations.

### Diagnostics from linters (not just LSPs)

- Open [`python/script.py`](python/script.py): ruff should flag the
  `import json` line as unused (`F401`).
- Open [`rust/src/main.rs`](rust/src/main.rs) and run `cargo clippy`:
  clippy should flag `nums.iter().cloned().map(double).collect()` →
  `Vec<i32>` chain.
- Open [`nix/example.nix`](nix/example.nix): statix flags the inlineable
  `let greeting = …`, deadnix flags the unused `unusedArg` parameter.

### Format-on-save

Save any file — the formatter listed in the table above should rewrite
it. Try adding extra whitespace, save, and watch it normalize.

### Tailwind completion

- Open [`javascript-typescript/Component.tsx`](javascript-typescript/Component.tsx).
- Add a new `className="…"` and start typing `bg-` — `tailwindcss-language-server`
  should suggest the full palette.
- Hover any existing class (e.g. `rounded-lg`) → should show the
  resolved CSS.

### Live preview

In-editor `tinymist` preview panes are flaky on Linux — VSCode's WebView
can't reliably reach the local data-plane port, and Helix/Zed have no
first-class preview. Compile-and-show is the reliable workflow:

**VSCode:** Command palette → `Typst: Export the Opened File as Specified
Format and Show the Result` (command id `tinymist.exportCurrentFileAndShow`).
Or set the config so every save auto-exports — `home/shared/vscode-settings.nix`
ships:
```
tinymist.exportPdf       = "onSave"
tinymist.showExportFileIn = "editorTab"
```
Just save the `.typ`; the PDF opens in a tab via the `tomoki1207.pdf`
extension (already in the dev-env's extension set).

**Emacs:** save the file. The `typst-ts-mode` `after-save-hook` runs `typst
compile` and opens the resulting PDF in a side window via `pdf-tools`
(`auto-revert-mode` keeps the buffer in sync). No external viewer.

**Helix / Neovim / Zed:** side-by-side terminal:
```sh
cd examples/typst
typst watch doc.typ      # recompile on every save → doc.pdf
zathura doc.pdf &        # vim-keys PDF viewer, auto-reloads on file change
```
Both binaries are on PATH from `nix develop` and from each
`nix run .#<editor>` wrapper.

### DAP (Rust)

- [`rust/src/main.rs`](rust/src/main.rs): set a breakpoint on the
  `let total = …` line, run the debugger:
  - VSCode: F5 with the `vadimcn.vscode-lldb` extension (already baked).
  - Neovim: `:DapToggleBreakpoint`, then `:DapContinue` (uses `codelldb`).
  - Helix: `:debug-start` after declaring a `[debugger.binary]` block.

## A note on the `examples/` content

These files are **examples**, not tests. They're tracked because they're
useful as a discoverability surface — open one when you want to know what
this dev-env can do without reading 600 lines of README. They don't get
exercised by `nix flake check`, so feel free to mess with them.
