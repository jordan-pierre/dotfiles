-- Code Linting with nvim-lint
-- Replaces deprecated none-ls for linting

return {
  "mfussenegger/nvim-lint",
  lazy = false,
  config = function()
    local lint = require("lint")

    -- Configure linters by filetype
    lint.linters_by_ft = {
      python = { "ruff" },
      javascript = { "eslint" },
      typescript = { "eslint" },
      jsx = { "eslint" },
      tsx = { "eslint" },
      lua = { "luacheck" },
    }

    -- Lint on file write
    local lint_group = vim.api.nvim_create_augroup("NvimLint", { clear = true })
    vim.api.nvim_create_autocmd("BufWritePost", {
      group = lint_group,
      callback = function()
        lint.try_lint()
      end,
    })

    -- Also lint on InsertLeave (optional - lints after you finish typing)
    vim.api.nvim_create_autocmd("InsertLeave", {
      group = lint_group,
      callback = function()
        lint.try_lint()
      end,
    })
  end,
}
