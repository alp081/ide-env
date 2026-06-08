{
  description = "Reusable home-manager dev environment for JS/TS, Rust, and Typst";

  nixConfig.extra-experimental-features = [ "nix-command" "flakes" ];

  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";

    home-manager = {
      url = "github:nix-community/home-manager/master";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    rust-overlay = {
      url = "github:oxalica/rust-overlay";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    nix-vscode-extensions = {
      url = "github:nix-community/nix-vscode-extensions";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    emacs-overlay = {
      url = "github:nix-community/emacs-overlay";
      inputs.nixpkgs.follows = "nixpkgs";
    };
  };

  outputs =
    inputs@{
      self,
      nixpkgs,
      home-manager,
      rust-overlay,
      nix-vscode-extensions,
      emacs-overlay,
      ...
    }:
    let
      lib = nixpkgs.lib;
      supportedSystems = [ "x86_64-linux" "aarch64-linux" ];
      forAllSystems = f: lib.genAttrs supportedSystems (system: f system);

      mkPkgs =
        system:
        import nixpkgs {
          inherit system;
          overlays = [
            rust-overlay.overlays.default
            nix-vscode-extensions.overlays.default
            emacs-overlay.overlays.default
          ];
          config.allowUnfreePredicate =
            pkg:
            builtins.elem (lib.getName pkg) [
              "vscode"
              "vscode-extension-vadimcn-vscode-lldb"
              "terraform" # BSL since 1.5.x — opentofu is the FOSS fork
            ];
        };

      envOr = name: fallback:
        let value = builtins.getEnv name;
        in if value == "" then fallback else value;

      editorNames = [ "vscode" "neovim" "helix" "zed" "emacs" ];

      defaultEditors = lib.genAttrs editorNames (_: true);
      noEditors      = lib.genAttrs editorNames (_: false);

      onlyEditor = name: noEditors // { ${name} = true; };

      # Parse a comma-separated list of editor names into the {vscode=…;neovim=…;…}
      # shape that mkHome expects. Unknown names are ignored. Empty string yields
      # `null`, so the caller can detect "unset" and fall back to defaults.
      parseEditorList = str:
        if str == "" then null
        else
          let
            requested = lib.filter (n: n != "") (lib.splitString "," str);
            knownRequested = lib.filter (n: lib.elem n editorNames) requested;
          in
            noEditors // lib.genAttrs knownRequested (_: true);

      mkHome =
        {
          username,
          homeDirectory ? "/home/${username}",
          system ? "x86_64-linux",
          stateVersion ? "26.05",
          editors ? defaultEditors,
        }:
        home-manager.lib.homeManagerConfiguration {
          pkgs = mkPkgs system;
          extraSpecialArgs = {
            inherit inputs;
            enabledEditors = defaultEditors // editors;
          };
          modules = [
            {
              home = {
                inherit username homeDirectory stateVersion;
              };
            }
            ./home
          ];
        };

      # Shared knobs for env-driven configs. Reads USER/HOME/NIX_SYSTEM from the
      # caller's shell so we don't bake user identity into the flake.
      genericArgs = {
        username = envOr "USER" "tester";
        homeDirectory = envOr "HOME" "/home/tester";
        system = envOr "NIX_SYSTEM" builtins.currentSystem;
      };
    in
    {
      lib = {
        inherit mkHome mkPkgs defaultEditors noEditors onlyEditor parseEditorList;
      };

      homeConfigurations = {
        # All editors on (current behavior). Lets IDE_ENV_EDITORS override at
        # eval time: `IDE_ENV_EDITORS=vscode,neovim home-manager switch
        # --flake .#generic --impure`. Unset = all editors, for backward compat.
        generic = mkHome (genericArgs // {
          editors =
            let parsed = parseEditorList (envOr "IDE_ENV_EDITORS" "");
            in if parsed == null then defaultEditors else parsed;
        });
      }
      # Per-editor presets: `home-manager switch --flake .#vscode --impure` etc.
      # Each turns on exactly one editor; all language modules + cli-tools
      # remain installed (that's the project's contract).
      // lib.genAttrs editorNames (name:
        mkHome (genericArgs // { editors = onlyEditor name; })
      );

      devShells = forAllSystems (
        system:
        let pkgs = mkPkgs system;
        in {
          # `nix develop` with no arg → full toolchain, no editors. Best
          # default for new clones: gives you every LSP/formatter/linter
          # and the CLI tools, but doesn't pull a window-bound editor.
          default = import ./shells/full.nix { inherit pkgs; };
          full = import ./shells/full.nix { inherit pkgs; };
          # Per-language shells for project-local use (`nix develop .#rust`,
          # etc.). Smaller closures than `full`.
          javascript = import ./shells/javascript.nix { inherit pkgs; };
          rust = import ./shells/rust.nix { inherit pkgs; };
          typst = import ./shells/typst.nix { inherit pkgs; };
        }
      );

      # Standalone per-editor packages. Each one bakes the dev-env's
      # extensions / plugins / wiring into a single derivation that can be
      # consumed without going through home-manager:
      #   nix run github:USER/ide-env#vscode
      #   nix profile install github:USER/ide-env#neovim
      # The point: no HM, no risk of clobbering the user's own config. Each
      # editor's standalone scope is documented in its packages/<name>.nix.
      packages = forAllSystems (
        system:
        let pkgs = mkPkgs system;
        in {
          vscode = import ./packages/vscode.nix { inherit pkgs; };
          neovim = import ./packages/neovim.nix { inherit pkgs; };
          helix  = import ./packages/helix.nix  { inherit pkgs; };
          zed    = import ./packages/zed.nix    { inherit pkgs; };
          emacs  = import ./packages/emacs.nix  { inherit pkgs; };
        }
      );

      formatter = forAllSystems (system: (mkPkgs system).alejandra);

      # `nix flake check` runs each derivation here. The point is to assert
      # that every advertised CLI diagnostic actually fires on its example
      # file — so the docs ("statix flags X, tflint flags Y, …") stay true
      # over time. Each check is a runCommand that runs the tool against
      # the planted example, greps for the expected pattern, and fails
      # loudly if the pattern is missing.
      checks = forAllSystems (
        system:
        let
          pkgs = mkPkgs system;

          # Rust 1.95.0 toolchain with rust-analyzer, clippy, rustfmt — the
          # same shape `home/languages/rust.nix` exposes, so cargo check
          # and cargo clippy don't drift between editor and `nix flake check`.
          rustToolchain = pkgs.rust-bin.stable.latest.default.override {
            extensions = [ "rust-src" "clippy" "rustfmt" ];
          };

          # Helper: assert that `tool` produces output containing `pattern`
          # when run on the planted example file under `path`. The check
          # succeeds (touches $out) when the pattern is found.
          mustFlag = name: tool: path: pattern: nativeBuildInputs:
            pkgs.runCommand "check-${name}" { inherit nativeBuildInputs; } ''
              cd ${self}
              if ! ${tool} ${path} 2>&1 | grep -qE ${lib.escapeShellArg pattern}; then
                echo "FAIL: ${name}"
                echo "Expected output of \`${tool} ${path}\` to match: ${pattern}"
                ${tool} ${path} 2>&1 || true
                exit 1
              fi
              touch $out
            '';

          # Same shape but exits 0 cleanly on the example (no bait).
          mustPass = name: tool: path: nativeBuildInputs:
            pkgs.runCommand "check-${name}" { inherit nativeBuildInputs; } ''
              cd ${self}
              ${tool} ${path} 2>&1
              touch $out
            '';
        in
        {
          # Linters that should *find* the planted bait on their example.
          ruff-finds-F401 =
            mustFlag "ruff-F401" "${pkgs.ruff}/bin/ruff check"
              "examples/python/" "F401" [ ];

          basedpyright-finds-arg-type =
            mustFlag "basedpyright-arg-type"
              "${pkgs.basedpyright}/bin/basedpyright"
              "examples/python/script.py" "reportArgumentType" [ ];

          statix-finds-repeated-home =
            mustFlag "statix-repeated-home"
              "${pkgs.statix}/bin/statix check"
              "examples/nix/" "first assigned here" [ ];

          deadnix-finds-unused-arg =
            mustFlag "deadnix-unusedArg"
              "${pkgs.deadnix}/bin/deadnix"
              "examples/nix/" "Unused lambda pattern" [ ];

          biome-finds-unused-helper =
            pkgs.runCommand "check-biome-unused" {
              nativeBuildInputs = [ pkgs.biome ];
            } ''
              cd ${self}/examples/javascript-typescript
              biome lint hello.ts 2>&1 | tee /tmp/biome.out || true
              if ! grep -q "noUnusedVariables\|unusedHelper" /tmp/biome.out; then
                echo "FAIL: biome did not flag unusedHelper in hello.ts"
                exit 1
              fi
              touch $out
            '';

          ansible-lint-finds-missing-name =
            pkgs.runCommand "check-ansible-lint" {
              nativeBuildInputs = [ pkgs.ansible-lint pkgs.python3 ];
            } ''
              export HOME=$(mktemp -d)
              cd ${self}
              # ansible-lint exits 2 when it finds issues — capture and grep.
              ansible-lint examples/ansible/ 2>&1 | tee /tmp/al.out || true
              if ! grep -qE "(name|missing)" /tmp/al.out; then
                echo "FAIL: ansible-lint did not flag the un-named task"
                exit 1
              fi
              touch $out
            '';

          tflint-finds-unused-local =
            pkgs.runCommand "check-tflint" {
              nativeBuildInputs = [ pkgs.tflint ];
            } ''
              cd ${self}/examples/terraform
              tflint 2>&1 | tee /tmp/tfl.out || true
              if ! grep -qE "(unused_local|terraform_unused_declarations)" /tmp/tfl.out; then
                echo "FAIL: tflint did not flag unused_local"
                exit 1
              fi
              touch $out
            '';

          clippy-finds-cloned-instead-of-copied =
            pkgs.runCommand "check-clippy" {
              nativeBuildInputs = [
                rustToolchain
                pkgs.openssl
                pkgs.pkg-config
              ];
            } ''
              export HOME=$(mktemp -d)
              cp -r ${self}/examples/rust example
              chmod -R +w example
              cd example
              cargo clippy --offline 2>&1 | tee /tmp/clippy.out || true
              if ! grep -q "cloned_instead_of_copied" /tmp/clippy.out; then
                echo "FAIL: clippy did not flag cloned_instead_of_copied"
                exit 1
              fi
              touch $out
            '';

          # Things that should pass silently on their example.
          alejandra-clean =
            mustPass "alejandra-clean"
              "${pkgs.alejandra}/bin/alejandra --check"
              "examples/nix/" [ ];

          terraform-fmt-clean =
            pkgs.runCommand "check-terraform-fmt" {
              nativeBuildInputs = [ pkgs.terraform ];
            } ''
              export TF_CLI_CONFIG_FILE=/dev/null
              cd ${self}/examples/terraform
              terraform fmt -check -recursive 2>&1
              touch $out
            '';

          tofu-fmt-clean =
            pkgs.runCommand "check-tofu-fmt" {
              nativeBuildInputs = [ pkgs.opentofu ];
            } ''
              cd ${self}/examples/opentofu
              tofu fmt -check -recursive 2>&1
              touch $out
            '';

          typst-compiles =
            pkgs.runCommand "check-typst-compiles" {
              nativeBuildInputs = [ pkgs.typst pkgs.dejavu_fonts ];
              TYPST_FONT_PATHS = "${pkgs.dejavu_fonts}/share/fonts";
            } ''
              cd ${self}
              typst compile examples/typst/doc.typ $out
            '';

          # Repo hygiene: our own Nix code must pass alejandra.
          alejandra-self =
            pkgs.runCommand "check-alejandra-self" {
              nativeBuildInputs = [ pkgs.alejandra ];
            } ''
              cd ${self}
              alejandra --check flake.nix home packages shells 2>&1
              touch $out
            '';
        }
      );
    };
}
