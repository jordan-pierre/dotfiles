-- Key hints and group labels for the leader prefixes

return {
  "folke/which-key.nvim",
  event = "VeryLazy",
  opts = {
    spec = {
      { "<leader>e", group = "file tree" },
      { "<leader>f", group = "find" },
      { "<leader>r", group = "search / ripgrep" },
      { "<leader>g", group = "git" },
    },
  },
}
