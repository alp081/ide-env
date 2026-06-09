{ pkgs }:
let
  # Wrap statix + deadnix as a single LSP via efm-langserver so editors that
  # only speak LSP (Helix, Zed, Emacs/eglot) can surface their findings as
  # in-buffer diagnostics. statix has a `--stdin --format=errfmt` mode; deadnix
  # only emits JSON, so we pipe it through jq to produce errfmt-compatible
  # lines that efm can parse with a regex.
  deadnixErrfmt = pkgs.writeShellScript "deadnix-errfmt" ''
    exec ${pkgs.deadnix}/bin/deadnix --output-format=json /dev/stdin \
      | ${pkgs.jq}/bin/jq -r '.results[]? | "deadnix:\(.line):\(.column): warning: \(.message)"'
  '';

  # tflint emits JSON only; wrap with jq to turn each issue into an errfmt
  # line so efm can hand it back as a diagnostic.
  tflintErrfmt = pkgs.writeShellScript "tflint-errfmt" ''
    cd "''${1:-.}"
    exec ${pkgs.tflint}/bin/tflint --format=json --recursive 2>/dev/null | ${pkgs.jq}/bin/jq -r '
      .issues[]? |
      "\(.range.filename):\(.range.start.line):\(.range.start.column): warning: \(.message) (\(.rule.name))"
    '
  '';

  efmConfig = pkgs.writeText "efm-langserver.yaml" ''
    version: 2
    root-markers:
      - flake.nix
      - ansible.cfg
      - .terraform-version
      - .git/
    languages:
      nix:
        - lint-command: '${pkgs.statix}/bin/statix check --stdin --format=errfmt -'
          lint-stdin: true
          lint-formats:
            - '%f>%l:%c:%t:%n:%m'
          lint-source: statix
        - lint-command: '${deadnixErrfmt}'
          lint-stdin: true
          lint-formats:
            - '%f:%l:%c: %t%*[a-z]: %m'
          lint-source: deadnix
      yaml:
        - lint-command: '${pkgs.ansible-lint}/bin/ansible-lint -q --offline --nocolor --parseable -'
          lint-stdin: true
          lint-formats:
            - '%f:%l: %m'
          lint-source: ansible-lint
      hcl:
        - lint-command: '${tflintErrfmt} "''${INPUT%/*}"'
          lint-stdin: false
          root-markers:
            - .terraform-version
            - .tflint.hcl
            - .git/
          lint-formats:
            - '%f:%l:%c: %t%*[a-z]: %m'
          lint-source: tflint
      terraform:
        - lint-command: '${tflintErrfmt} "''${INPUT%/*}"'
          lint-stdin: false
          root-markers:
            - .terraform-version
            - .tflint.hcl
            - .git/
          lint-formats:
            - '%f:%l:%c: %t%*[a-z]: %m'
          lint-source: tflint
  '';
in
{
  settings = {
    theme = "tokyonight";
    editor = {
      line-number = "relative";
      cursorline = true;
      soft-wrap.enable = true;
      lsp = {
        display-messages = true;
        display-inlay-hints = true;
      };
    };
  };

  languages = {
    language-server = {
      vtsls = {
        command = "${pkgs.vtsls}/bin/vtsls";
        args = [ "--stdio" ];
      };
      rust-analyzer = {
        # rust-bin.stable.latest.default doesn't ship `rust-analyzer` as a
        # binary unless you .override with extensions; use the standalone
        # nixpkgs package so the path always resolves.
        command = "${pkgs.rust-analyzer}/bin/rust-analyzer";
        config.check.command = "clippy";
      };
      tinymist = {
        command = "${pkgs.tinymist}/bin/tinymist";
        config.formatterMode = "typstyle";
      };
      tailwindcss-ls = {
        command = "${pkgs.tailwindcss-language-server}/bin/tailwindcss-language-server";
        args = [ "--stdio" ];
      };
      eslint = {
        command = "${pkgs.vscode-langservers-extracted}/bin/vscode-eslint-language-server";
        args = [ "--stdio" ];
        config = {
          validate = "on";
          experimental.useFlatConfig = true;
        };
      };
      biome = {
        command = "${pkgs.biome}/bin/biome";
        args = [ "lsp-proxy" ];
      };
      nixd = {
        command = "${pkgs.nixd}/bin/nixd";
      };
      terraform-ls = {
        command = "${pkgs.terraform-ls}/bin/terraform-ls";
        args = [ "serve" ];
      };
      tofu-ls = {
        command = "${pkgs.tofu-ls}/bin/tofu-ls";
      };
      ansible-language-server = {
        command = "${pkgs.ansible-language-server}/bin/ansible-language-server";
        args = [ "--stdio" ];
      };
      basedpyright = {
        command = "${pkgs.basedpyright}/bin/basedpyright-langserver";
        args = [ "--stdio" ];
        config.basedpyright.analysis.typeCheckingMode = "basic";
      };
      ruff = {
        command = "${pkgs.ruff}/bin/ruff";
        args = [ "server" ];
      };
      efm = {
        command = "${pkgs.efm-langserver}/bin/efm-langserver";
        args = [ "-c" "${efmConfig}" ];
      };
    };

    language = [
      {
        name = "typescript";
        scope = "source.ts";
        file-types = [ "ts" "mts" "cts" ];
        roots = [ "package.json" "tsconfig.json" ];
        language-servers = [ "vtsls" "eslint" "biome" ];
        formatter = {
          command = "${pkgs.biome}/bin/biome";
          args = [ "format" "--stdin-file-path=a.ts" ];
        };
        auto-format = true;
      }
      {
        name = "tsx";
        scope = "source.tsx";
        file-types = [ "tsx" ];
        roots = [ "package.json" "tsconfig.json" ];
        language-servers = [ "vtsls" "eslint" "biome" "tailwindcss-ls" ];
        formatter = {
          command = "${pkgs.biome}/bin/biome";
          args = [ "format" "--stdin-file-path=a.tsx" ];
        };
        auto-format = true;
      }
      # Helix's built-in defaults for javascript/jsx point at
      # `typescript-language-server`, which is not on the standalone wrapper's
      # PATH. Override with vtsls + eslint + biome (same toolchain as ts/tsx).
      {
        name = "javascript";
        scope = "source.js";
        file-types = [ "js" "mjs" "cjs" ];
        roots = [ "package.json" "tsconfig.json" ];
        language-servers = [ "vtsls" "eslint" "biome" ];
        formatter = {
          command = "${pkgs.biome}/bin/biome";
          args = [ "format" "--stdin-file-path=a.js" ];
        };
        auto-format = true;
      }
      {
        name = "jsx";
        scope = "source.jsx";
        file-types = [ "jsx" ];
        roots = [ "package.json" "tsconfig.json" ];
        language-servers = [ "vtsls" "eslint" "biome" "tailwindcss-ls" ];
        formatter = {
          command = "${pkgs.biome}/bin/biome";
          args = [ "format" "--stdin-file-path=a.jsx" ];
        };
        auto-format = true;
      }
      {
        name = "rust";
        scope = "source.rust";
        file-types = [ "rs" ];
        roots = [ "Cargo.toml" "Cargo.lock" ];
        language-servers = [ "rust-analyzer" ];
        debugger = {
          name = "codelldb";
          transport = "tcp";
          command = "${pkgs.vscode-extensions.vadimcn.vscode-lldb}/share/vscode/extensions/vadimcn.vscode-lldb/adapter/codelldb";
          port-arg = "--port {}";
          templates = [
            {
              name = "binary";
              request = "launch";
              completion = [
                {
                  name = "binary";
                  completion = "filename";
                }
              ];
              args.program = "{0}";
            }
          ];
        };
        auto-format = true;
      }
      {
        name = "typst";
        scope = "source.typst";
        file-types = [ "typ" ];
        roots = [ ];
        language-servers = [ "tinymist" ];
        auto-format = true;
      }
      {
        name = "nix";
        scope = "source.nix";
        file-types = [ "nix" ];
        roots = [ "flake.nix" "shell.nix" ];
        # efm-langserver runs statix + deadnix as in-buffer diagnostics so the
        # CLI linters show up as squiggles, not just `statix check` output.
        language-servers = [ "nixd" "efm" ];
        formatter.command = "${pkgs.alejandra}/bin/alejandra";
        auto-format = true;
      }
      {
        name = "hcl";
        scope = "source.hcl";
        file-types = [ "hcl" ];
        roots = [ ];
        language-servers = [ "terraform-ls" "efm" ];
        auto-format = true;
      }
      {
        name = "terraform";
        scope = "source.hcl";
        file-types = [ "tf" "tfvars" ];
        roots = [ ];
        language-servers = [ "terraform-ls" "efm" ];
        auto-format = true;
      }
      # For OpenTofu projects, prefer tofu-ls by overriding the language
      # server list in the project/user Helix config. We keep terraform-ls
      # as the generic *.tf default to avoid running two HCL LSPs at once.
      {
        name = "yaml";
        scope = "source.yaml";
        file-types = [ "yml" "yaml" ];
        roots = [ ];
        language-servers = [ "ansible-language-server" "efm" ];
      }
      {
        name = "python";
        scope = "source.python";
        file-types = [ "py" "pyi" "pyw" ];
        roots = [ "pyproject.toml" "setup.py" "requirements.txt" ];
        language-servers = [ "basedpyright" "ruff" ];
        formatter = {
          command = "${pkgs.ruff}/bin/ruff";
          args = [ "format" "-" ];
        };
        auto-format = true;
      }
    ];
  };
}
