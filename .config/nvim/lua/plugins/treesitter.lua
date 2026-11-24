-- Syntax Highlighting with Treesitter
-- Neovim 0.12 has built-in treesitter for 7 languages (C, Lua, Markdown, Vim, etc.)
-- This adds Python support

return {
  "nvim-treesitter/nvim-treesitter",
  lazy = false,
  build = ":TSUpdate",
  config = function()
    pcall(function()
      local ts = require("nvim-treesitter")

      -- Install Python and markdown parsers (markdown is needed by render-markdown.nvim)
      ts.install({ "python", "markdown", "markdown_inline" })
    end)

    -- Enable treesitter highlighting for Python files
    local ts_group = vim.api.nvim_create_augroup("TreesitterHighlight", { clear = true })
    vim.api.nvim_create_autocmd("FileType", {
      group = ts_group,
      pattern = "python",
      callback = function()
        vim.treesitter.start()
      end,
    })
  end,
}
