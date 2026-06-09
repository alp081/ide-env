{ pkgs }:
{
  # Plugin set — used by the HM module and by the standalone package
  # (packages/neovim.nix).
  plugins = with pkgs.vimPlugins; [
    { plugin = nvim-treesitter.withPlugins (p: with p; [
      bash
      css
      html
      javascript
      json
      lua
      markdown
      markdown_inline
      nix
      python
      rust
      toml
      tsx
      typescript
      typst
      vim
      vimdoc
      yaml
    ]); }
    # Textobjects on top of nvim-treesitter — gives `vif`/`vaf` (inner/outer
    # function), `vic`/`vac` (class), etc. Registered via `configs.setup` in
    # initLua. Built-in vim.treesitter handles highlighting; this only adds
    # the query-driven motions.
    nvim-treesitter-textobjects
    nvim-lspconfig
    blink-cmp
    friendly-snippets
    conform-nvim
    nvim-lint
    nvim-dap
    nvim-dap-ui
    nvim-dap-virtual-text
    telescope-nvim
    gitsigns-nvim
    which-key-nvim
    tokyonight-nvim
  ];

  # External binaries used by the standalone Neovim package. Home Manager gets
  # these from home/languages/*.nix; `nix run .#neovim` needs its own PATH.
  runtimeTools = with pkgs; [
    # Formatter and linter commands resolved by conform.nvim/nvim-lint.
    # LSP and DAP adapters use absolute store paths in initLua, so they do
    # not need to be on PATH for `nix run .#neovim`.
    biome
    eslint
    prettier
    typstyle
    alejandra
    opentofu
    rust-bin.stable.latest.default
    ruff
    statix
    deadnix
    tflint
    ansible-lint
    # PDF workflow for the typst example (typst watch + zathura).
    typst
    zathura
  ];

  # init.lua. Contains hard-coded /nix/store paths for every LSP / formatter
  # / debug adapter — that's the whole point, they don't drift across machines.
  # Kept as a string so both `programs.neovim.initLua` and a standalone wrapper
  # can consume it (the standalone path writes it to a file and points
  # `nvim -u` at it).
  initLua = ''
    vim.o.number = true
    vim.o.relativenumber = true
    vim.cmd.colorscheme("tokyonight")

    local lsp = vim.lsp

    lsp.config.vtsls = {
      cmd = { "${pkgs.vtsls}/bin/vtsls", "--stdio" },
      filetypes = { "javascript", "javascriptreact", "typescript", "typescriptreact" },
      root_markers = { "package.json", "tsconfig.json", ".git" },
    }

    lsp.config.rust_analyzer = {
      -- pkgs.rust-bin.stable.latest.default does NOT ship rust-analyzer as
      -- a binary unless you .override with extensions. Use the standalone
      -- nixpkgs package — same fix as helix/zed/vscode/emacs.
      cmd = { "${pkgs.rust-analyzer}/bin/rust-analyzer" },
      filetypes = { "rust" },
      root_markers = { "Cargo.toml" },
      settings = { ["rust-analyzer"] = { check = { command = "clippy" } } },
    }

    lsp.config.tinymist = {
      cmd = { "${pkgs.tinymist}/bin/tinymist" },
      filetypes = { "typst" },
      settings = { formatterMode = "typstyle", exportPdf = "onType" },
    }

    lsp.config.tailwindcss = {
      cmd = { "${pkgs.tailwindcss-language-server}/bin/tailwindcss-language-server", "--stdio" },
    }

    lsp.config.nixd = {
      cmd = { "${pkgs.nixd}/bin/nixd" },
      filetypes = { "nix" },
      root_markers = { "flake.nix", ".git" },
    }

    lsp.config.terraformls = {
      cmd = { "${pkgs.terraform-ls}/bin/terraform-ls", "serve" },
      filetypes = { "terraform", "hcl", "tf" },
      root_markers = { ".terraform", "*.tf", ".git" },
    }

    lsp.config.tofuls = {
      cmd = { "${pkgs.tofu-ls}/bin/tofu-ls" },
      filetypes = { "terraform", "hcl", "tf" },
      root_markers = { ".terraform", ".opentofu", "*.tf", ".git" },
    }

    lsp.config.ansiblels = {
      cmd = { "${pkgs.ansible-language-server}/bin/ansible-language-server", "--stdio" },
      filetypes = { "yaml.ansible" },
      root_markers = { "ansible.cfg", ".ansible-lint", ".git" },
    }

    -- ansible-language-server only attaches to filetype `yaml.ansible`, but
    -- Neovim's default for `.yml` / `.yaml` is plain `yaml`. Auto-detect
    -- Ansible by directory patterns + the unambiguous `playbook.yml` name.
    -- We deliberately do NOT match `main.yml` or `site.yml` at the top
    -- level — those collide with Helm charts, k8s manifests, and other
    -- yaml ecosystems. The directory patterns below cover real Ansible
    -- layouts; pure-playbook projects can still rely on `playbook.yml`.
    vim.filetype.add({
      filename = {
        ["playbook.yml"]      = "yaml.ansible",
        ["playbook.yaml"]     = "yaml.ansible",
        ["requirements.yml"]  = "yaml.ansible",
        ["requirements.yaml"] = "yaml.ansible",
      },
      pattern = {
        [".*/playbooks/.*%.ya?ml"]            = "yaml.ansible",
        [".*/roles/.*/tasks/.*%.ya?ml"]       = "yaml.ansible",
        [".*/roles/.*/handlers/.*%.ya?ml"]    = "yaml.ansible",
        [".*/roles/.*/vars/.*%.ya?ml"]        = "yaml.ansible",
        [".*/roles/.*/defaults/.*%.ya?ml"]    = "yaml.ansible",
        [".*/group_vars/.*%.ya?ml"]           = "yaml.ansible",
        [".*/host_vars/.*%.ya?ml"]            = "yaml.ansible",
      },
    })

    lsp.config.basedpyright = {
      cmd = { "${pkgs.basedpyright}/bin/basedpyright-langserver", "--stdio" },
      filetypes = { "python" },
      root_markers = { "pyproject.toml", "setup.py", "setup.cfg", "requirements.txt", "Pipfile", ".git" },
      settings = {
        basedpyright = {
          analysis = { typeCheckingMode = "basic" };
        };
      },
    }

    lsp.enable({ "vtsls", "rust_analyzer", "tinymist", "tailwindcss",
                 "nixd", "terraformls", "ansiblels", "basedpyright" })
    -- OpenTofu projects should prefer tofu-ls, but do not enable both
    -- terraformls and tofuls for the same buffer unless you want duplicate diagnostics.

    -- Tree-sitter textobjects (v2 / main-branch API).
    -- Highlighting stays on Neovim 0.11+'s built-in vim.treesitter; this only
    -- adds the query-driven motions (`vif` / `vaf` / `vic` / `vac`).
    -- The textobjects.scm queries ship with the textobjects plugin itself.
    require("nvim-treesitter-textobjects").setup({
      select = { lookahead = true },
    })
    do
      local ts_select = require("nvim-treesitter-textobjects.select")
      local function tsmap(key, query)
        vim.keymap.set({ "x", "o" }, key, function()
          ts_select.select_textobject(query, "textobjects")
        end, { desc = "ts: " .. query })
      end
      tsmap("af", "@function.outer")
      tsmap("if", "@function.inner")
      tsmap("ac", "@class.outer")
      tsmap("ic", "@class.inner")
    end

    require("conform").setup({
      formatters_by_ft = {
        javascript = { "biome" },
        javascriptreact = { "biome" },
        typescript = { "biome" },
        typescriptreact = { "biome" },
        rust = { "rustfmt" },
        typst = { "typstyle" },
        nix = { "alejandra" },
        terraform = { "terraform_fmt" },
        tf = { "terraform_fmt" },
        hcl = { "terraform_fmt" },
        python = { "ruff_format", "ruff_organize_imports" },
      },
      formatters = {
        terraform_fmt = { command = "${pkgs.opentofu}/bin/tofu" },
      },
      format_on_save = { timeout_ms = 2000, lsp_format = "fallback" },
    })

    -- nvim-lint's bundled biomejs.lua parses biome 1.x text output (looks for
    -- the `×` glyph) which the 2.x release replaced with `!`. Override args
    -- + parser to use biome's JSON reporter — version-stable.
    -- biome puts the JSON on stdout *only when given a file-path arg*; with
    -- stdin biome reformats and dumps the file content to stdout instead.
    do
      local biome = require("lint").linters.biomejs
      biome.args = { "lint", "--reporter=json" }
      biome.stdin = false
      biome.stream = "stdout"
      biome.parser = function(output, _)
        local diags = {}
        local ok, parsed = pcall(vim.json.decode, output)
        if not ok or not parsed or not parsed.diagnostics then return diags end
        local sev_map = {
          error       = vim.diagnostic.severity.ERROR,
          warning     = vim.diagnostic.severity.WARN,
          information = vim.diagnostic.severity.INFO,
          hint        = vim.diagnostic.severity.HINT,
        }
        for _, d in ipairs(parsed.diagnostics) do
          local loc = d.location or {}
          local s = (loc.start) or {}
          local e = (loc["end"]) or {}
          table.insert(diags, {
            source   = "biomejs",
            lnum     = (tonumber(s.line) or 1) - 1,
            col      = (tonumber(s.column) or 1) - 1,
            end_lnum = (tonumber(e.line) or 1) - 1,
            end_col  = (tonumber(e.column) or 1) - 1,
            message  = d.message or "",
            code     = d.category or "biome",
            severity = sev_map[d.severity] or vim.diagnostic.severity.WARN,
          })
        end
        return diags
      end
    end

    -- nvim-lint isn't an LSP — it only runs when explicitly triggered.
    -- Wire BufEnter / BufWritePost / InsertLeave so biomejs / eslint /
    -- ruff / statix / tflint get refreshed when the buffer changes
    -- meaningfully. BufReadPost is intentionally NOT used: it can fire
    -- before FileType is set, leaving try_lint with no filetype to look
    -- linters up by. BufEnter fires after the buffer is fully initialized
    -- (including filetype) and re-fires when you switch back to a buffer.
    vim.api.nvim_create_autocmd({ "BufEnter", "BufWritePost", "InsertLeave" }, {
      callback = function() require("lint").try_lint() end,
    })

    require("lint").linters_by_ft = {
      -- biome covers lint + format checks; eslint kept as secondary for
      -- projects that ship their own .eslintrc.
      javascript      = { "biomejs", "eslint" },
      javascriptreact = { "biomejs", "eslint" },
      typescript      = { "biomejs", "eslint" },
      typescriptreact = { "biomejs", "eslint" },
      python          = { "ruff" },
      nix             = { "statix", "deadnix" },
      terraform       = { "tflint" },
      tf              = { "tflint" },
      ["yaml.ansible"]= { "ansible_lint" },
    }

    require("blink.cmp").setup({
      keymap = { preset = "default" },
      sources = { default = { "lsp", "path", "snippets", "buffer" } },
      fuzzy = { implementation = "prefer_rust_with_warning" },
    })

    local dap = require("dap")
    dap.adapters.codelldb = {
      type = "server",
      port = "''${port}",
      executable = {
        command = "${pkgs.vscode-extensions.vadimcn.vscode-lldb}/share/vscode/extensions/vadimcn.vscode-lldb/adapter/codelldb",
        args = { "--port", "''${port}" },
      },
    }

    -- Open .pdf in zathura (detached) instead of loading bytes into a
    -- buffer. Closest analogue to vscode-pdf / pdf-tools that neovim has
    -- without a fragile plugin. `:silent !zathura ...` also works ad-hoc.
    vim.api.nvim_create_autocmd({ "BufReadCmd", "FileReadCmd" }, {
      pattern = "*.pdf",
      callback = function(ev)
        if vim.fn.executable("zathura") == 1 then
          vim.fn.jobstart({ "zathura", ev.file }, { detach = true })
        end
        vim.schedule(function() vim.cmd("bwipeout!") end)
      end,
    })
  '';
}
