-- Indent Guides with indent-blankline

return {
  "lukas-reineke/indent-blankline.nvim",
  lazy = false,
  main = "ibl",
  config = function()
    require("ibl").setup({
      indent = {
        char = "▎",
        tab_char = "▎",
        smart_indent_cap = true,
        priority = 1,
      },
      whitespace = {
        highlight = "IblWhitespace",
        remove_blankline_trail = true,
      },
      scope = {
        enabled = true,
        char = "▎",
        show_start = true,
        show_end = true,
        injected_languages = true,
        priority = 500,
      },
      exclude = {
        filetypes = {
          "lspinfo",
          "packer",
          "checkhealth",
          "help",
          "man",
          "gitcommit",
          "TelescopePrompt",
          "TelescopeResults",
          "NvimTree",
          "neo-tree",
          "",
        },
        buftypes = {
          "terminal",
          "nofile",
          "quickfix",
          "prompt",
        },
      },
    })
  end,
}
