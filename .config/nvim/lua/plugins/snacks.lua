-- Snacks: only the picker and image modules. Snacks loads a module only when
-- its options are passed in opts, so the other modules stay off.

local function picker()
  return require("snacks").picker
end

return {
  "folke/snacks.nvim",
  lazy = false,
  priority = 1000,
  opts = {
    picker = {
      -- Centered box: input and list stacked on top, preview below.
      layout = {
        layout = {
          box = "vertical",
          width = 0.92,
          min_width = 100,
          height = 0.9,
          {
            box = "vertical",
            border = "rounded",
            title = "{title} {live} {flags}",
            title_pos = "center",
            { win = "input", height = 1, border = "bottom" },
            { win = "list", border = "none" },
          },
          { win = "preview", title = "{preview}", border = "rounded", height = 0.5 },
        },
      },
      follow = true,
      sources = {
        files = {
          hidden = true,
          ignored = false,
          exclude = { "node_modules", ".git", "dist" },
        },
      },
    },
    image = { enabled = true },
  },
  keys = {
    { "<leader><space>", function() picker().files() end, desc = "Quick open file" },
    { "<leader>ff", function() picker().recent() end, desc = "Recent files" },
    { "<leader>fg", function() picker().grep() end, desc = "Grep project" },
    { "<leader>fb", function() picker().buffers() end, desc = "Buffers" },
    { "<leader>rg", function() picker().grep() end, desc = "Grep project" },
    {
      "<leader>rd",
      function() picker().grep({ dirs = { vim.fn.expand("%:p:h") } }) end,
      desc = "Grep current file's folder",
    },
    {
      "<leader>rt",
      function()
        vim.ui.input({ prompt = "Grep glob (e.g. *.py, *.sql): " }, function(glob)
          if glob and glob ~= "" then
            picker().grep({ glob = glob })
          end
        end)
      end,
      desc = "Grep by file glob",
    },
    {
      "<leader>rc",
      function()
        local ok, state = pcall(function()
          return require("neo-tree.sources.manager").get_state("filesystem")
        end)
        local node = ok and state and state.tree and state.tree:get_node()
        if not node then
          vim.notify("No Neo-tree node under cursor", vim.log.levels.WARN)
          return
        end
        local path = node.type == "directory" and node.path or vim.fn.fnamemodify(node.path, ":h")
        picker().grep({ dirs = { path } })
      end,
      desc = "Grep Neo-tree node's folder",
    },
  },
}
