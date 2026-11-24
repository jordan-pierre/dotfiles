-- Render markdown in the buffer (headings, tables, code blocks, lists)

return {
  "MeanderingProgrammer/render-markdown.nvim",
  ft = { "markdown" },
  dependencies = { "nvim-treesitter/nvim-treesitter", "nvim-tree/nvim-web-devicons" },
  config = function()
    require("render-markdown").setup({})

    vim.keymap.set("n", "<leader>mr", "<cmd>RenderMarkdown buf_toggle<CR>", { noremap = true, silent = true, desc = "Toggle markdown rendering" })
  end,
}
