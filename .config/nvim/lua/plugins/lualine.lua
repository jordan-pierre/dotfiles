-- Statusline with lualine + worktree display

return {
  "nvim-lualine/lualine.nvim",
  lazy = false,
  dependencies = { "nvim-tree/nvim-web-devicons" },
  config = function()
    -- Worktree detection function (cached to avoid repeated git calls)
    local worktree_cache = {}
    local function get_current_worktree()
      local cwd = vim.fn.getcwd()

      -- Return cached value if available
      if worktree_cache[cwd] then
        return worktree_cache[cwd]
      end

      -- Try to detect worktree from .git file
      local git_file = io.open(".git", "r")
      if git_file then
        local content = git_file:read("*a")
        git_file:close()

        local worktree_path = content:match("gitdir:%s+(.+)")
        if worktree_path then
          local name = worktree_path:match("([^/]+)/%.git")
          if name then
            worktree_cache[cwd] = name
            return name
          end
        end
      end

      -- Fallback: extract from current directory
      local name = cwd:match("([^/]+)$")
      worktree_cache[cwd] = name or "main"
      return worktree_cache[cwd]
    end

    -- Catppuccin mocha colors, with the filename and right-hand sections transparent
    -- so the bar doesn't draw a solid block over the terminal background.
    local theme = require("lualine.themes.catppuccin-mocha")
    for _, mode in pairs(theme) do
      for _, section in ipairs({ "c", "x" }) do
        if mode[section] then
          mode[section].bg = "NONE"
        end
      end
    end

    require("lualine").setup({
      options = {
        icons_enabled = true,
        theme = theme,
        component_separators = { left = "│", right = "│" },
        section_separators = { left = "", right = "" },
        disabled_filetypes = {
          statusline = {},
          winbar = {},
        },
        always_divide_middle = true,
        globalstatus = true,
      },
      sections = {
        lualine_a = { "mode" },
        lualine_b = { "branch", "diff", { "diagnostics", symbols = { error = "E", warn = "W", info = "I", hint = "H" } } },
        lualine_c = {
          {
            "filename",
            file_status = true,
            newfile_status = true,
            path = 1,
          },
        },
        lualine_x = {
          {
            function()
              return "⎇ " .. get_current_worktree()
            end,
            cond = function()
              return vim.fn.isdirectory(".git") == 1
            end,
            color = { fg = "#89b4fa" },
          },
          "encoding",
          "fileformat",
          "filetype",
        },
        lualine_y = { "progress" },
        lualine_z = {
          function()
            return string.format("%d:%d / %d", vim.fn.line("."), vim.fn.col("."), vim.fn.line("$"))
          end,
        },
      },
      inactive_sections = {
        lualine_a = {},
        lualine_b = {},
        lualine_c = { "filename" },
        lualine_x = { "location" },
        lualine_y = {},
        lualine_z = {},
      },
      tabline = {},
      winbar = {},
      inactive_winbar = {},
      extensions = { "neo-tree" },
    })
  end,
}
