{ pkgs }:
let
  # Tree-sitter grammars for the dev-env languages plus a few common ones.
  # `treesit-extra-load-path` (in extraConfig) tells Emacs where to find these.
  treesit-grammars = pkgs.emacsPackages.treesit-grammars.with-grammars (p: [
    p.tree-sitter-nix
    p.tree-sitter-rust
    p.tree-sitter-typescript
    p.tree-sitter-tsx
    p.tree-sitter-javascript
    p.tree-sitter-typst
    p.tree-sitter-bash
    p.tree-sitter-json
    p.tree-sitter-yaml
    p.tree-sitter-html
    p.tree-sitter-css
    p.tree-sitter-markdown
    p.tree-sitter-toml
    p.tree-sitter-elisp
    p.tree-sitter-hcl  # terraform / opentofu
    p.tree-sitter-python
  ]);
in
{
  package = pkgs.emacs30-pgtk;

  # epkgs callback used by both `programs.emacs.extraPackages` and the
  # standalone `emacs.pkgs.withPackages` call. Identical package set.
  packagesFn = epkgs: with epkgs; [
    # Completion / minibuffer
    vertico
    marginalia
    orderless
    corfu
    cape

    # UI / modeline / theme
    doom-modeline
    ef-themes
    all-the-icons
    nerd-icons
    which-key

    # Editing / project
    magit
    projectile
    direnv
    exec-path-from-shell
    paredit
    vterm

    # LSP (eglot is built-in to Emacs 29+; no package needed). flycheck
    # for non-LSP linting; conform-style format-on-save via apheleia.
    flycheck
    apheleia

    # In-Emacs PDF viewer (used for the typst compile-and-view workflow —
    # `auto-revert-mode` keeps the buffer in sync as typst rewrites the
    # PDF, so no external viewer is needed).
    pdf-tools

    # Org + roam + appearance
    org-roam
    org-roam-ui
    org-roam-ql
    org-superstar
    org-appear
    ox-typst
    ox-gfm

    # Languages (major modes — LSPs come from the dev-env's
    # languages/ modules and are picked up via PATH)
    nix-mode
    nix-ts-mode
    typst-ts-mode
    rust-mode
    markdown-mode
    yaml-mode
    dockerfile-mode
    terraform-mode
    ansible
    ansible-doc
    json-mode

    # Tree-sitter grammar bundle (must come from extraPackages so the
    # symlink ends up under the same emacs share dir).
    treesit-grammars
  ];

  # Substantive wiring: tree-sitter, ts-mode remap, eglot server registration
  # for every dev-env LSP, apheleia format-on-save, flycheck checkers for the
  # CLI-only Nix linters (statix, deadnix), direnv per-project env, and PATH
  # propagation when launched from a GUI. Personal config (theme, keybindings,
  # org templates, etc.) is still the user's responsibility — those don't
  # belong in a shared module.
  extraConfig = ''
    ;; ─── tree-sitter ────────────────────────────────────────────────────
    (setq treesit-extra-load-path '("${treesit-grammars}/lib"))

    (dolist (entry '((nix-mode        . nix-ts-mode)
                     (rust-mode       . rust-ts-mode)
                     (typescript-mode . typescript-ts-mode)
                     (js-mode         . js-ts-mode)
                     (json-mode       . json-ts-mode)
                     (yaml-mode       . yaml-ts-mode)
                     (bash-mode       . bash-ts-mode)
                     (css-mode        . css-ts-mode)
                     (python-mode     . python-ts-mode)))
      (add-to-list 'major-mode-remap-alist entry))

    (add-to-list 'auto-mode-alist '("\\.typ\\'" . typst-ts-mode))

    ;; JS/TS family. typescript-ts-mode and friends are built into Emacs 30
    ;; but only register their auto-mode-alist entries when their .el file
    ;; is loaded — and nothing forces that to happen. Without these explicit
    ;; entries, opening foo.ts lands in fundamental-mode (no highlighting,
    ;; no eglot, nothing).
    (add-to-list 'auto-mode-alist '("\\.ts\\'"  . typescript-ts-mode))
    (add-to-list 'auto-mode-alist '("\\.tsx\\'" . tsx-ts-mode))
    (add-to-list 'auto-mode-alist '("\\.jsx\\'" . tsx-ts-mode))
    (add-to-list 'auto-mode-alist '("\\.mjs\\'" . js-ts-mode))
    (add-to-list 'auto-mode-alist '("\\.cjs\\'" . js-ts-mode))
    ;; Override Emacs' default `("\\.js\\'" . javascript-mode)` so .js gets
    ;; the tree-sitter mode (which our eglot/apheleia/hooks all target).
    (add-to-list 'auto-mode-alist '("\\.js\\'"  . js-ts-mode))

    ;; ─── PATH from shell ────────────────────────────────────────────────
    ;; When launched as a GUI app (not via emacsclient inside a shell),
    ;; Emacs misses the user's PATH / NIX_PATH / direnv exports. Pull them
    ;; in so spawned LSPs and formatters see the same env as a terminal.
    (when (display-graphic-p)
      (require 'exec-path-from-shell nil t)
      (when (fboundp 'exec-path-from-shell-initialize)
        (exec-path-from-shell-initialize)))

    ;; ─── direnv ─────────────────────────────────────────────────────────
    ;; Per-project shells via .envrc — picks up `use flake` and friends.
    (require 'direnv nil t)
    (when (fboundp 'direnv-mode) (direnv-mode))

    ;; ─── eglot: register every dev-env LSP at its store path ────────────
    ;; Server binaries are pinned to /nix/store, so they never drift across
    ;; machines and never need a `download server` button.
    (with-eval-after-load 'eglot
      (dolist (entry
               '(((nix-mode nix-ts-mode)
                  . ("${pkgs.nixd}/bin/nixd"))
                 ((rust-mode rust-ts-mode)
                  . ("${pkgs.rust-analyzer}/bin/rust-analyzer"))
                 ((typescript-ts-mode tsx-ts-mode js-ts-mode)
                  . ("${pkgs.vtsls}/bin/vtsls" "--stdio"))
                 ((typst-ts-mode)
                  . ("${pkgs.tinymist}/bin/tinymist"))
                 ((terraform-mode)
                  . ("${pkgs.terraform-ls}/bin/terraform-ls" "serve"))
                 ((python-mode python-ts-mode)
                  . ("${pkgs.basedpyright}/bin/basedpyright-langserver" "--stdio"))))
        (add-to-list 'eglot-server-programs entry)))

    ;; YAML is multi-purpose — only attach ansible-language-server when the
    ;; surrounding directory looks like an Ansible project, otherwise eglot
    ;; would fight a generic YAML use of the buffer.
    (defun ide-env--maybe-eglot-ansible ()
      (when (or (locate-dominating-file default-directory "ansible.cfg")
                (locate-dominating-file default-directory "playbook.yml"))
        (with-eval-after-load 'eglot
          (add-to-list 'eglot-server-programs
                       '((yaml-mode yaml-ts-mode)
                         . ("${pkgs.ansible-language-server}/bin/ansible-language-server" "--stdio"))))
        (eglot-ensure)))
    (add-hook 'yaml-mode-hook    #'ide-env--maybe-eglot-ansible)
    (add-hook 'yaml-ts-mode-hook #'ide-env--maybe-eglot-ansible)

    ;; Auto-start eglot in every supported language mode.
    (dolist (hook '(nix-ts-mode-hook
                    rust-ts-mode-hook
                    typescript-ts-mode-hook
                    tsx-ts-mode-hook
                    js-ts-mode-hook
                    typst-ts-mode-hook
                    terraform-mode-hook
                    python-ts-mode-hook))
      (add-hook hook #'eglot-ensure))

    ;; ─── apheleia: format-on-save, one formatter per language ───────────
    (with-eval-after-load 'apheleia
      (setf (alist-get 'alejandra apheleia-formatters)
            (list "${pkgs.alejandra}/bin/alejandra" "--quiet"))
      (setf (alist-get 'biome apheleia-formatters)
            (list "${pkgs.biome}/bin/biome" "format"
                  "--stdin-file-path" 'filepath))
      (setf (alist-get 'rustfmt apheleia-formatters)
            (list "${pkgs.rust-bin.stable.latest.default}/bin/rustfmt"
                  "--edition" "2021"))
      (setf (alist-get 'typstyle apheleia-formatters)
            (list "${pkgs.typstyle}/bin/typstyle"))
      (setf (alist-get 'ruff-format apheleia-formatters)
            (list "${pkgs.ruff}/bin/ruff" "format"
                  "--stdin-filename" 'filepath "-"))
      (setf (alist-get 'terraform-fmt apheleia-formatters)
            (list "${pkgs.terraform}/bin/terraform" "fmt" "-"))
      (dolist (entry '((nix-ts-mode        . alejandra)
                       (typescript-ts-mode . biome)
                       (tsx-ts-mode        . biome)
                       (js-ts-mode         . biome)
                       (rust-ts-mode       . rustfmt)
                       (typst-ts-mode      . typstyle)
                       (python-ts-mode     . ruff-format)
                       (terraform-mode     . terraform-fmt)))
        (setf (alist-get (car entry) apheleia-mode-alist) (cdr entry))))
    (add-hook 'after-init-hook
              (lambda ()
                (when (fboundp 'apheleia-global-mode)
                  (apheleia-global-mode 1))))

    ;; ─── flycheck: statix + deadnix as in-buffer Nix diagnostics ────────
    ;; nixd handles type / eval diagnostics. statix and deadnix are CLI
    ;; tools with no LSP mode of their own, so we wrap them as flycheck
    ;; checkers — their findings show as squiggles in the buffer.
    ;;
    ;; flycheck has to be loaded eagerly. Otherwise everything below sits
    ;; inside `with-eval-after-load` and never executes, because nothing
    ;; else in the config triggers flycheck to load (the would-be triggers
    ;; — `(flycheck-mode 1)` calls — only exist inside the hooks we're
    ;; about to add, which themselves only get added once flycheck loads).
    (require 'flycheck)
    (with-eval-after-load 'flycheck
      (flycheck-define-checker nix-statix
        "Nix anti-pattern linter."
        :command ("${pkgs.statix}/bin/statix" "check" "--stdin"
                  "--format=errfmt" "-")
        :standard-input t
        :error-patterns
        ((warning "<stdin>>" line ":" column ":W:"
                  (one-or-more digit) ":" (message) line-end))
        :modes (nix-mode nix-ts-mode))
      (add-to-list 'flycheck-checkers 'nix-statix)

      (flycheck-define-checker nix-deadnix
        "Nix dead-code linter."
        :command ("${pkgs.deadnix}/bin/deadnix"
                  "--output-format=json" "/dev/stdin")
        :standard-input t
        :error-parser
        (lambda (output checker buffer)
          (when (and output (not (string-empty-p (string-trim output))))
            (let* ((data (json-parse-string output
                                            :object-type 'alist
                                            :array-type 'list))
                   (results (alist-get 'results data)))
              (mapcar
               (lambda (r)
                 (flycheck-error-new-at
                  (alist-get 'line r)
                  (alist-get 'column r)
                  'warning
                  (alist-get 'message r)
                  :checker checker
                  :buffer buffer
                  :filename (buffer-file-name buffer)))
               results))))
        :modes (nix-mode nix-ts-mode))
      (add-to-list 'flycheck-checkers 'nix-deadnix)

      ;; Chain both so they run together (statix first, deadnix after).
      (defun ide-env--enable-nix-flycheck ()
        (when (derived-mode-p 'nix-mode 'nix-ts-mode)
          (flycheck-mode 1)
          (flycheck-select-checker 'nix-statix)
          (flycheck-add-next-checker 'nix-statix '(warning . nix-deadnix) t)))
      (add-hook 'nix-mode-hook    #'ide-env--enable-nix-flycheck)
      (add-hook 'nix-ts-mode-hook #'ide-env--enable-nix-flycheck)

      ;; tflint for terraform — JSON output → flycheck diagnostics.
      (flycheck-define-checker terraform-tflint-ide-env
        "Terraform linter via tflint --format=json."
        :command ("${pkgs.tflint}/bin/tflint" "--format=json" "--recursive"
                  (eval (or (file-name-directory (or (buffer-file-name) "")) default-directory)))
        :error-parser
        (lambda (output checker buffer)
          (when (and output (not (string-empty-p (string-trim output))))
            (let* ((data (json-parse-string output :object-type 'alist :array-type 'list))
                   (issues (alist-get 'issues data)))
              (mapcar
               (lambda (i)
                 (let* ((rng (alist-get 'range i))
                        (start (alist-get 'start rng))
                        (rule (alist-get 'rule i)))
                   (flycheck-error-new-at
                    (alist-get 'line start)
                    (alist-get 'column start)
                    (pcase (alist-get 'severity rule)
                      ("error" 'error) ("warning" 'warning) (_ 'info))
                    (format "%s (%s)" (alist-get 'message i) (alist-get 'name rule))
                    :checker checker :buffer buffer
                    :filename (buffer-file-name buffer))))
               issues))))
        :modes (terraform-mode))
      (add-to-list 'flycheck-checkers 'terraform-tflint-ide-env)
      (add-hook 'terraform-mode-hook
                (lambda ()
                  (flycheck-mode 1)
                  (flycheck-select-checker 'terraform-tflint-ide-env)))

      ;; JS/TS lint diagnostics — surfaces biome's noUnusedVariables and
      ;; friends in the buffer, parity with Helix's biome LSP and Neovim's
      ;; nvim-lint biomejs. eglot/vtsls handles the TypeScript service
      ;; diagnostics through flymake; this runs alongside on the lint axis.
      ;;
      ;; Strategy: prefer biome when biome.json is in the project tree
      ;; (covers our examples + biome-first projects), fall back to eslint
      ;; when an .eslintrc.* exists (covers real-world legacy projects).
      ;; source-inplace keeps biome's config-discovery anchored to the
      ;; project root.
      ;; Like :predicate above, :error-parser also has to be a named
      ;; function — anonymous lambdas don't survive flycheck-define-checker's
      ;; macro expansion in this build, the parser silently returns nil,
      ;; and flycheck reports 0 diagnostics even when biome found some.
      (defun ide-env--biome-parse (output checker buffer)
        ;; flycheck merges stdout and stderr into `output`. biome 2.x prints
        ;; "The --json option is unstable/experimental ..." to stderr, which
        ;; lands before the JSON and breaks `json-parse-string`. Strip
        ;; everything up to the first `{` to isolate the JSON document.
        (when (and output (string-match "{" output))
          (condition-case _
              (let* ((output (substring output (match-beginning 0)))
                     (data (json-parse-string output
                                              :object-type 'alist
                                              :array-type 'list))
                     (diagnostics (alist-get 'diagnostics data)))
                (mapcar
                 (lambda (d)
                   (let* ((loc (alist-get 'location d))
                          (start (alist-get 'start loc)))
                     (flycheck-error-new-at
                      (or (alist-get 'line start) 1)
                      (or (alist-get 'column start) 1)
                      (pcase (alist-get 'severity d)
                        ("error" 'error)
                        ("warning" 'warning)
                        (_ 'info))
                      (alist-get 'message d)
                      :checker checker
                      :buffer buffer
                      :filename (buffer-file-name buffer))))
                 diagnostics))
            (json-parse-error nil))))
      (flycheck-define-checker javascript-biome-ide-env
        "JS/TS lint via biome --reporter=json.
Uses source-original (the on-disk file) rather than source-inplace —
biome reports the same diagnostics either way, but source-original
avoids any temp-file edge cases."
        :command ("${pkgs.biome}/bin/biome" "lint" "--reporter=json"
                  source-original)
        :error-parser ide-env--biome-parse
        :modes (typescript-ts-mode tsx-ts-mode js-ts-mode))
      (add-to-list 'flycheck-checkers 'javascript-biome-ide-env)
      (setq-default flycheck-javascript-eslint-executable
                    "${pkgs.eslint}/bin/eslint")
      (dolist (hook '(typescript-ts-mode-hook
                      tsx-ts-mode-hook
                      js-ts-mode-hook))
        (add-hook hook
                  (lambda ()
                    (flycheck-mode 1)
                    (cond
                     ((locate-dominating-file default-directory "biome.json")
                      (flycheck-select-checker 'javascript-biome-ide-env))
                     ((or (locate-dominating-file default-directory ".eslintrc.json")
                          (locate-dominating-file default-directory ".eslintrc.js")
                          (locate-dominating-file default-directory ".eslintrc.cjs")
                          (locate-dominating-file default-directory ".eslintrc")
                          (locate-dominating-file default-directory "eslint.config.js")
                          (locate-dominating-file default-directory "eslint.config.mjs"))
                      (flycheck-select-checker 'javascript-eslint))))))

      ;; ansible-lint for Ansible YAML — parseable text format.
      ;; flycheck-define-checker's macro wraps the :predicate argument
      ;; with `#'` itself, so passing an inline `(lambda)` or `#'(lambda)`
      ;; ends up with double-quoting and trips `functionp`. The reliable
      ;; way is to define a named function and pass the bare symbol; the
      ;; macro's `#'` wraps the symbol cleanly into `(function symbol)`.
      (defun ide-env--ansible-project-p ()
        (or (locate-dominating-file default-directory "ansible.cfg")
            (locate-dominating-file default-directory "playbook.yml")))
      (flycheck-define-checker ansible-lint-ide-env
        "Ansible YAML linter via ansible-lint."
        :command ("${pkgs.ansible-lint}/bin/ansible-lint" "-q" "--offline"
                  "--nocolor" "--parseable" source)
        :error-patterns
        ((warning line-start (file-name) ":" line ":" (message) line-end))
        :modes (yaml-mode yaml-ts-mode)
        :predicate ide-env--ansible-project-p)
      (add-to-list 'flycheck-checkers 'ansible-lint-ide-env)
      (add-hook 'yaml-mode-hook
                (lambda ()
                  (when (or (locate-dominating-file default-directory "ansible.cfg")
                            (locate-dominating-file default-directory "playbook.yml"))
                    (flycheck-mode 1)
                    (flycheck-select-checker 'ansible-lint-ide-env))))
      (add-hook 'yaml-ts-mode-hook
                (lambda ()
                  (when (or (locate-dominating-file default-directory "ansible.cfg")
                            (locate-dominating-file default-directory "playbook.yml"))
                    (flycheck-mode 1)
                    (flycheck-select-checker 'ansible-lint-ide-env)))))

    ;; ─── typst: compile-on-save + open the PDF inside Emacs ─────────────
    ;; Same idea as the VSCode `tinymist.exportPdf = "onSave"` setting,
    ;; but using pdf-tools' embedded viewer (no external zathura needed).
    ;; pdf-tools' first open in a fresh profile compiles `epdfinfo` once
    ;; (cached after); auto-revert-mode keeps the PDF buffer in sync as
    ;; typst rewrites the file.
    (defun ide-env--typst-compile-and-show ()
      "Compile the current .typ file with `typst compile` and show the PDF."
      (when (derived-mode-p 'typst-ts-mode)
        (let* ((src (buffer-file-name))
               (pdf (concat (file-name-sans-extension src) ".pdf"))
               (proc (start-process "typst-compile" "*typst-compile*"
                                    "${pkgs.typst}/bin/typst" "compile" src)))
          (set-process-sentinel
           proc
           (lambda (p _ev)
             (when (and (eq (process-status p) 'exit)
                        (= (process-exit-status p) 0)
                        (file-exists-p pdf))
               (let ((win (get-buffer-window (find-buffer-visiting pdf))))
                 (if win
                     ;; Already visible — buffer auto-revert refreshes it.
                     (with-current-buffer (window-buffer win) (revert-buffer t t))
                   ;; Not visible — display in a side window.
                   (display-buffer (find-file-noselect pdf)
                                   '((display-buffer-in-side-window)
                                     (side . right)
                                     (window-width . 0.5)))
                   (with-current-buffer (find-buffer-visiting pdf)
                     (when (fboundp 'pdf-view-mode) (pdf-view-mode))
                     (auto-revert-mode 1))))))))))
    (add-hook 'typst-ts-mode-hook
              (lambda ()
                (add-hook 'after-save-hook
                          #'ide-env--typst-compile-and-show nil t)))
  '';
}
