-- Fast Code Completion with blink.cmp

return {
  "Saghen/blink.cmp",
  lazy = false,
  dependencies = { "rafamadriz/friendly-snippets" },
  version = "*",
  config = function()
    require("blink.cmp").setup({
      keymap = {
        preset = "super-tab",
      },
      appearance = {
        use_nvim_cmp_as_default = false,
      },
      signature = {
        enabled = true,
      },
      snippets = {
        preset = "luasnip",
      },
      sources = {
        default = { "lsp", "path", "snippets", "buffer" },
      },
      completion = {
        menu = {
          border = "rounded",
        },
        documentation = {
          auto_show = true,
          auto_show_delay_ms = 200,
          window = {
            border = "rounded",
          },
        },
      },
    })
  end,
}
