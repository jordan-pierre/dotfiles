-- Seamless navigation between Vim/Neovim splits and Tmux panes

return {
  "christoomey/vim-tmux-navigator",
  lazy = false,
  config = function()
    -- vim-tmux-navigator handles Ctrl+hjkl automatically
    -- No additional configuration needed; plugin works out of the box
    -- Requires tmux conditional bindings (already in ~/.config/tmux/tmux.conf)
  end,
}
