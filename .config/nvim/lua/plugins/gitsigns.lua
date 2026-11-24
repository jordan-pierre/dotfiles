-- Git Signs in Gutter with gitsigns

return {
  "lewis6991/gitsigns.nvim",
  lazy = false,
  config = function()
    require("gitsigns").setup({
      signs = {
        add = { text = "▌" },
        change = { text = "▌" },
        delete = { text = "_" },
        topdelete = { text = "‾" },
        changedelete = { text = "~" },
        untracked = { text = "┆" },
      },
      signcolumn = true,
      numhl = false,
      linehl = false,
      word_diff = false,
      watch_gitdir = {
        interval = 1000,
        follow_files = true,
      },
      attach_to_untracked = true,
      current_line_blame = false,
      current_line_blame_opts = {
        virt_text = true,
        virt_text_pos = "eol",
      },
      sign_priority = 6,
      update_debounce = 100,
      status_formatter = nil,
      max_file_length = 40000,
      preview_config = {
        border = "rounded",
        style = "minimal",
        relative = "cursor",
        row = 0,
        col = 0,
      },
      on_attach = function(bufnr)
        -- Keybindings for this buffer
        local opts = { buffer = bufnr, noremap = true, silent = true }
        local gs = require("gitsigns")

        vim.keymap.set("n", "<leader>ghp", gs.preview_hunk_inline, vim.tbl_extend("force", opts, { desc = "Preview hunk" }))
        vim.keymap.set("n", "]h", gs.next_hunk, vim.tbl_extend("force", opts, { desc = "Next hunk" }))
        vim.keymap.set("n", "[h", gs.prev_hunk, vim.tbl_extend("force", opts, { desc = "Previous hunk" }))
        vim.keymap.set("n", "<leader>ghd", gs.diffthis, vim.tbl_extend("force", opts, { desc = "Diff this file" }))
        vim.keymap.set("n", "<leader>ghb", gs.blame_line, vim.tbl_extend("force", opts, { desc = "Blame line" }))
        vim.keymap.set("n", "<leader>ghB", gs.toggle_current_line_blame, vim.tbl_extend("force", opts, { desc = "Toggle line blame" }))
      end,
    })
  end,
}
