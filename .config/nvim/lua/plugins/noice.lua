-- Command-line popup, centered on screen, with the 📡 icon for `:`

return {
  "folke/noice.nvim",
  event = "VeryLazy",
  opts = {
    cmdline = {
      enabled = true,
      view = "cmdline_popup",
      opts = {
        border = { style = "rounded", padding = { 0, 1 } },
        position = { row = "40%", col = "50%" },
        size = { width = 60, height = "auto" },
      },
      format = {
        cmdline = { pattern = "^:", icon = "📡 ", lang = "vim" },
        search_down = { kind = "search", pattern = "^/", icon = " ", lang = "regex" },
        search_up = { kind = "search", pattern = "^%?", icon = " ", lang = "regex" },
        filter = { pattern = "^:%s*!", icon = " ", lang = "bash" },
        lua = { pattern = "^:%s*lua%s+", icon = " ", lang = "lua" },
        help = { pattern = "^:%s*he?l?p?%s+", icon = " " },
        input = {},
      },
    },
    -- Multi-line command output (:hi, :messages) opens at the top and takes focus,
    -- so the text can be selected and copied. Press q to close.
    views = {
      -- Short messages (the mini view, which notify falls back to) at the top center.
      mini = {
        position = { row = 1, col = "50%" },
        align = "message-center",
      },
      top_messages = {
        backend = "split",
        enter = true,
        position = "top",
        size = "40%",
        close = { keys = { "q" } },
      },
    },
    routes = {
      {
        filter = { event = "msg_show", min_height = 2 },
        view = "top_messages",
      },
    },
  },
}
