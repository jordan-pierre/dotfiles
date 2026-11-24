-- Git Worktree Management with git-worktree.nvim + Telescope

return {
  "calebdw/git-worktree.nvim",
  lazy = false,
  dependencies = { "plenary.nvim", "telescope.nvim" },
  config = function()
    require("git-worktree").setup({
      change_directory_command = "cd",
      update_on_change = true,
      update_on_change_command = "e .",
      clearjumps_on_change = true,
      autopush = false,
    })

    -- Load telescope extension
    require("telescope").load_extension("git_worktree")

    -- Keybinding: open worktree picker
    vim.keymap.set(
      "n",
      "<leader>gw",
      function()
        require("telescope").extensions.git_worktree.git_worktrees()
      end,
      { noremap = true, silent = true, desc = "Git worktree picker" }
    )

    -- Hooks for custom actions on worktree switch
    require("git-worktree").on_tree_change(function(op, metadata)
      if op == require("git-worktree").Operations.Create then
        print("Worktree created: " .. metadata.path)
      elseif op == require("git-worktree").Operations.Switch then
        print("Switched to worktree: " .. metadata.path)
      elseif op == require("git-worktree").Operations.Delete then
        print("Worktree deleted: " .. metadata.path)
      end
    end)
  end,
}
