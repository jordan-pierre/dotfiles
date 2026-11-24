-- File Explorer Sidebar with neo-tree

return {
  "nvim-neo-tree/neo-tree.nvim",
  lazy = false,
  dependencies = {
    "nvim-lua/plenary.nvim",
    "nvim-tree/nvim-web-devicons",
    "MunifTanjim/nui.nvim",
  },
  config = function()
    require("neo-tree").setup({
      close_if_last_window = false,
      popup_border_style = "rounded",
      enable_git_status = true,
      enable_diagnostics = true,
      default_component_configs = {
        indent = {
          padding = 0,
        },
        icon = {
          folder_closed = "▸",
          folder_open = "▾",
          folder_empty = "▹",
          default = "•",
        },
        modified = {
          symbol = "[+]",
        },
        name = {
          trailing_slash = false,
          use_git_status_colors = true,
        },
        git_status = {
          symbols = {
            added = "✓",
            modified = "~",
            deleted = "✕",
            renamed = "→",
            untracked = "?",
            ignored = "⊘",
            unstaged = "!",
            staged = "+",
            conflict = "=",
          },
        },
      },
      window = {
        position = "left",
        width = 30,
        mappings = {
          ["<space>"] = "toggle_node",
          ["<enter>"] = "open",
          ["s"] = "open_split",
          ["v"] = "open_vsplit",
          ["t"] = "open_tabnew",
          ["w"] = "open_with_window_picker",
          ["C"] = "close_node",
          ["z"] = "close_all_nodes",
          ["R"] = "refresh",
        },
      },
      filesystem = {
        follow_current_file = { enabled = false },
        hijack_netrw_behavior = "open_current",
        use_libuv_file_watcher = true,
      },
    })

    -- Keybinding: toggle sidebar
    vim.keymap.set("n", "<leader>e", ":Neotree toggle<CR>", { noremap = true, silent = true, desc = "Toggle file explorer" })
  end,
}
