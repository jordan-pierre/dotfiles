-- Snippet Engine with LuaSnip + friendly-snippets

return {
  "L3MON4D3/LuaSnip",
  lazy = false,
  dependencies = { "rafamadriz/friendly-snippets" },
  config = function()
    local luasnip = require("luasnip")

    -- Load friendly-snippets
    require("luasnip.loaders.from_vscode").lazy_load()
  end,
}
