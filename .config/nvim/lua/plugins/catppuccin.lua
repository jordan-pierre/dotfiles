-- Color Scheme with Catppuccin

return {
  "catppuccin/nvim",
  lazy = false,
  priority = 1000,
  config = function()
    require("catppuccin").setup({
      flavour = "mocha",
      background = {
        light = "latte",
        dark = "mocha",
      },
      transparent_background = true,
      show_end_of_buffer = false,
      term_colors = true,
      dim_inactive = {
        enabled = false,
      },
      no_italic = false,
      no_bold = false,
      styles = {
        comments = { "italic" },
        conditionals = { "bold" },
        loops = {},
        functions = { "bold" },
        keywords = {},
        strings = {},
        variables = {},
        numbers = {},
        booleans = { "bold" },
        properties = {},
        types = { "bold" },
        operators = {},
      },
      color_overrides = {},
      -- Brighter line numbers and blame text. Catppuccin's defaults are too dim on dark backgrounds.
      custom_highlights = function(colors)
        -- Floats: transparent like the noice popup, with blue borders. Snacks and which-key
        -- link their float groups to NormalFloat, so clearing it covers them too.
        local clear = { bg = "NONE" }
        local blue_border = { bg = "NONE", fg = colors.blue }
        local blue_title = { bg = "NONE", fg = colors.blue, bold = true }
        return {
          NormalFloat = clear,
          FloatTitle = blue_title,
          LineNr = { fg = colors.overlay1 },
          CursorLineNr = { fg = colors.lavender, bold = true },
          GitSignsCurrentLineBlame = { fg = colors.subtext0, italic = true },
          SnacksPicker = clear,
          SnacksPickerList = clear,
          SnacksPickerInput = clear,
          SnacksPickerPreview = clear,
          SnacksPickerBox = clear,
          SnacksNormalNC = clear,
          SnacksPickerListFooter = clear,
          SnacksPickerInputFooter = clear,
          SnacksPickerPreviewFooter = clear,
          SnacksFooter = clear,
          SnacksPickerBorder = blue_border,
          SnacksPickerBoxBorder = blue_border,
          SnacksPickerListBorder = blue_border,
          SnacksPickerInputBorder = blue_border,
          SnacksPickerPreviewBorder = blue_border,
          SnacksPickerTitle = blue_title,
          SnacksPickerListTitle = blue_title,
          SnacksPickerInputTitle = blue_title,
          SnacksPickerPreviewTitle = blue_title,
          WhichKeyNormal = clear,
          WhichKeyBorder = blue_border,
          WhichKeyTitle = blue_title,
        }
      end,
      default_integrations = true,
      integrations = {
        cmp = true,
        gitsigns = true,
        telescope = true,
        neo_tree = true,
        treesitter = true,
        native_lsp = {
          enabled = true,
          virtual_text = {
            errors = { "italic" },
            hints = { "italic" },
            warnings = { "italic" },
            information = { "italic" },
          },
          underlines = {
            errors = { "underline" },
            hints = { "underline" },
            warnings = { "underline" },
            information = { "underline" },
          },
          inlay_hints = {
            background = true,
          },
        },
        markdown = true,
        mason = true,
      },
    })

    vim.cmd.colorscheme("catppuccin")

    -- Customize crosshair cursor colors to work with catppuccin mocha
    vim.api.nvim_set_hl(0, "CursorLine", { underline = true, fg = "NONE" })
  end,
}
