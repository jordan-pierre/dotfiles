-- Scrollbar with Git & Diagnostic Indicators (nvim-scrollbar v2)

return {
  "petertriho/nvim-scrollbar",
  lazy = false,
  dependencies = { "lewis6991/gitsigns.nvim" },
  config = function()
    require("scrollbar").setup({
      exclude = {
        buftypes = { "terminal" },
        filetypes = {
          prompt = true,
          TelescopePrompt = true,
          noice = true,
          NvimTree = true,
        },
      },
      providers = {
        cursor = true,
        diagnostic = true,
        gitsigns = true,
        search = false,
      },
      -- Mark text matches the v2 defaults. Colors come from the v1 config.
      marks = {
        Cursor = { text = { "•" }, priority = 0, highlight = { fg = "#b4befe" } },
        Search = { text = { "-", "=" }, priority = 1, highlight = { fg = "#f38ba8" } },
        Error = { text = { "-", "=" }, priority = 2, highlight = { fg = "#f38ba8" } },
        Warn = { text = { "-", "=" }, priority = 3, highlight = { fg = "#f9e2af" } },
        Info = { text = { "-", "=" }, priority = 4, highlight = { fg = "#94e2d5" } },
        Hint = { text = { "-", "=" }, priority = 5, highlight = { fg = "#74c7ec" } },
        Misc = { text = { "-", "=" }, priority = 6, highlight = { fg = "#b4befe" } },
        GitAdd = { text = { "┃" }, priority = 7, highlight = { fg = "#a6e3a1" } },
        GitChange = { text = { "┃" }, priority = 7, highlight = { fg = "#f9e2af" } },
        GitDelete = { text = { "▁" }, priority = 7, highlight = { fg = "#f38ba8" } },
      },
      scrollbar = {
        events = {
          "BufWinEnter",
          "TabEnter",
          "TermEnter",
          "WinEnter",
          "CmdwinLeave",
          "TextChanged",
          "VimResized",
          "WinScrolled",
        },
      },
    })
  end,
}
