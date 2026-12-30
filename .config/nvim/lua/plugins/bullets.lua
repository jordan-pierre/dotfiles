-- List continuation in Markdown and text: bullets and numbering carry on at Enter

return {
  "dkarter/bullets.vim",
  ft = { "markdown", "text", "gitcommit" },
  init = function()
    vim.g.bullets_enabled_file_types = { "markdown", "text", "gitcommit" }
    vim.g.bullets_enable_in_empty_buffers = 0
  end,
}
