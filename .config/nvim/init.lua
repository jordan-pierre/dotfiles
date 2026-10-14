-- bootstrap lazy.nvim, LazyVim and your plugins
require("config.lazy")

-- For WezTerm: signal that this pane is nvim (used for pane detection).
-- For Tmux/other multiplexers: this is a no-op, so it's safe to keep.
if vim.env.WEZTERM_PANE and vim.env.WEZTERM_PANE ~= "" then
  vim.api.nvim_create_autocmd("VimEnter", {
    once = true,
    callback = function()
      -- base64("true") = "dHJ1ZQ=="
      vim.fn.jobstart({
        "sh", "-c",
        "printf '\\033]1337;SetUserVar=IS_NVIM=dHJ1ZQ==\\007' > /dev/tty",
      }, { detach = true })
    end,
  })
end
