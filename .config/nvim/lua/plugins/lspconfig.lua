-- LSP Configuration (ty + ruff)
-- Uses Neovim 0.12 pattern: vim.lsp.config() + vim.lsp.enable()

return {
  -- Mason: LSP server/tool installer
  {
    "williamboman/mason.nvim",
    lazy = false,
    config = function()
      require("mason").setup()
    end,
  },

  -- Mason-lspconfig: bridge between mason and nvim-lspconfig
  {
    "williamboman/mason-lspconfig.nvim",
    lazy = false,
    dependencies = { "mason.nvim" },
    config = function()
      require("mason-lspconfig").setup({
        ensure_installed = { "ty" }, -- Auto-install ty LSP server
        automatic_installation = true,
      })
    end,
  },

  -- Mason-tool-installer: auto-install non-LSP tools (ruff, formatters, etc.)
  {
    "WhoIsSethDaniel/mason-tool-installer.nvim",
    lazy = false,
    dependencies = { "mason.nvim" },
    config = function()
      require("mason-tool-installer").setup({
        ensure_installed = { "ruff" }, -- Auto-install ruff (linter/formatter)
      })
    end,
  },

  -- nvim-lspconfig: LSP server configurations
  {
    "neovim/nvim-lspconfig",
    lazy = false,
    dependencies = {
      "mason.nvim",
      "mason-lspconfig.nvim",
      "mason-tool-installer.nvim",
    },
    config = function()
      local lspconfig = require("lspconfig")

      -- References open in the Snacks picker (gr and grr)
      local references_picker = function()
        require("snacks").picker.lsp_references()
      end

      -- Shared on_attach callback for all LSP servers
      local on_attach = function(client, bufnr)
        local opts = { buffer = bufnr, noremap = true, silent = true }

        -- Keybindings
        vim.keymap.set("n", "gd", vim.lsp.buf.definition, opts)
        vim.keymap.set("n", "gr", references_picker, opts)
        vim.keymap.set("n", "grr", references_picker, opts)
        vim.keymap.set("n", "K", vim.lsp.buf.hover, opts)
        vim.keymap.set("n", "<leader>rn", vim.lsp.buf.rename, opts)
        vim.keymap.set("n", "<leader>ca", vim.lsp.buf.code_action, opts)
        vim.keymap.set("n", "<leader>d", vim.diagnostic.open_float, opts)
      end

      -- Configure ty (Python type checker LSP)
      -- Neovim 0.12 pattern: vim.lsp.config() defines the server
      vim.lsp.config("ty", {
        cmd = { "ty", "server" },
        filetypes = { "python" },
        root_dir = function(bufnr, on_dir)
          local root = vim.fs.root(bufnr, { "pyproject.toml", "setup.py", ".git" })
          if root then on_dir(root) end
        end,
        on_attach = on_attach,
        settings = {
          ty = {
            -- ty LSP settings can go here if needed
          },
        },
      })

      -- Enable ty LSP
      -- Note: mason-lspconfig auto-enables servers, but explicit enable is safe/clear
      vim.lsp.enable("ty")

      -- Diagnostic display settings
      vim.diagnostic.config({
        virtual_text = true,
        signs = true,
        underline = true,
        update_in_insert = false,
        severity_sort = true,
      })
    end,
  },
}
