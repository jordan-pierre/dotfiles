-- Code Formatting with conform.nvim
-- Replaces deprecated none-ls for formatting

return {
  "stevearc/conform.nvim",
  lazy = false,
  config = function()
    local conform = require("conform")

    conform.setup({
      formatters_by_ft = {
        python = { "ruff_format" },
        javascript = { "prettier" },
        typescript = { "prettier" },
        jsx = { "prettier" },
        tsx = { "prettier" },
        json = { "prettier" },
        lua = { "stylua" },
        markdown = { "prettier" },
        yaml = { "prettier" },
      },
      format_on_save = {
        timeout_ms = 500,
        lsp_fallback = true,
      },
      -- Run formatter asynchronously
      async = false,
    })

    -- Format on save autocommand
    -- Respects buffer flag _skip_format_next_write (set by <leader>wn)
    local format_group = vim.api.nvim_create_augroup("ConformFormat", { clear = true })
    vim.api.nvim_create_autocmd("BufWritePre", {
      group = format_group,
      callback = function(args)
        -- Skip formatting if flag is set (by <leader>wn keybinding)
        if vim.b._skip_format_next_write then
          return
        end
        conform.format({
          bufnr = args.buf,
          lsp_fallback = true,
          timeout_ms = 500,
        })
      end,
    })
  end,
}
