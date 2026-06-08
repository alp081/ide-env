// Open this file in any editor with tinymist configured. You should get:
// - syntax highlighting via tree-sitter
// - completion / hover on `#set`, `#figure(...)`, etc. from tinymist (LSP)
// - format-on-save via typstyle
//
// To see the rendered PDF — the in-editor preview pane is finicky on Linux
// (WebView ↔ localhost data-plane issues), so use compile-and-show instead:
//
//   VSCode:  Command palette → "Typst: Export the Opened File as Specified
//            Format and Show the Result"  (command id:
//            `tinymist.exportCurrentFileAndShow`). Or set
//            `tinymist.exportPdf = "onSave"` and just save the file — the
//            PDF opens in a VSCode tab via the `tomoki1207.pdf` extension.
//
//   Emacs:   Just save the file. The `typst-ts-mode-hook` runs `typst
//            compile` and opens the resulting PDF in a side window via
//            `pdf-tools` (auto-revert keeps it fresh). No external viewer.
//
//   Helix /  In a side terminal:
//   Neovim /     typst watch doc.typ      # recompiles on save → doc.pdf
//   Zed:         zathura doc.pdf &        # auto-reloads on file change
//            (Both binaries are on PATH from `nix develop` and from each
//             `nix run .#<editor>` wrapper.)

#set page(width: 12cm, height: auto, margin: 1cm)
#set text(font: "DejaVu Sans", size: 11pt)

= Anatomie d'un titre

Un paragraphe simple, en français pour tester la diacritique : *gras*,
_italique_, et un brin de `code inline`.

#figure(
  table(
    columns: 2,
    align: (left, right),
    [Outil], [Rôle],
    [tinymist], [LSP + preview],
    [typstyle], [formatter],
  ),
  caption: [Le minimum vital]
)

== Maths

$ integral_0^infinity e^(-x^2) dif x = sqrt(pi) / 2 $

Et une liste pour vérifier l'auto-format :

- premier item
- deuxième item
  - sous-item

#pagebreak()

== Code

```rust
fn main() {
    println!("Hello, typst!");
}
```
