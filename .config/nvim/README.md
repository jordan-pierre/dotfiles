# Neovim config

A Neovim setup for Python work, with Lua and Markdown support. It loads plugins with lazy.nvim, and each plugin gets its own file under `lua/plugins/`.

## Layout

| Path | Purpose |
|------|---------|
| `init.lua` | Sets the leader key, bootstraps lazy.nvim, and loads the plugin specs |
| `lua/vim-options.lua` | Editor options and keymaps, loaded before the plugins |
| `lua/plugins/` | One file per plugin. Remove a file to stop loading its plugin |

## Design decisions

| Decision | Rationale |
|----------|-----------|
| blink.cmp for completion | Fast completion with little config |
| conform and nvim-lint | conform handles format on save. nvim-lint runs ruff. Both replace the deprecated none-ls |
| `vim.lsp.config()` and `vim.lsp.enable()` | The Neovim 0.12 pattern for LSP setup |
| ty as the Python language server | Type checking in the editor. Mason installs it |
| ruff installed through Mason | Installs ruff as a tool that isn't an LSP server |
| Format on save | `<leader>wn` saves a buffer without formatting. It skips formatting safely, without a forced write |
| One file per plugin | Easy to enable or disable a plugin |
| Mouse enabled in all modes | `vim.opt.mouse = "a"` in `lua/vim-options.lua` |
| git-worktree plugin | Worktrees for agent work outside the PR-review workflow |

## Keybindings

| Key | Action | Defined in |
|-----|--------|------------|
| `<leader>e` | Toggle the file explorer (neo-tree) | `lua/plugins/neo-tree.lua` |
| `<leader>wf` | Format and save | `lua/vim-options.lua` |
| `<leader>wn` | Save without formatting | `lua/vim-options.lua` |
| `<leader>mr` | Toggle markdown rendering (render-markdown.nvim) | `lua/plugins/render-markdown.lua` |
| `<leader>gg` | LazyGit | `lua/plugins/lazygit.lua` |
| `<leader>gf` | LazyGit for the current file | `lua/plugins/lazygit.lua` |
| `<leader>gw` | Git worktree picker | `lua/plugins/git-worktree.lua` |
| `<leader>ghp` | Preview hunk | `lua/plugins/gitsigns.lua` |
| `<leader>ghd` | Diff this file | `lua/plugins/gitsigns.lua` |
| `<leader>ghb` | Blame line | `lua/plugins/gitsigns.lua` |
| `<leader>ghB` | Toggle inline line blame (off by default) | `lua/plugins/gitsigns.lua` |

Format on save runs by default through conform.nvim (`lua/plugins/conform.lua`).

## Related

- [tmux](../tmux/README.md): Ctrl+hjkl moves between Neovim splits and tmux panes through vim-tmux-navigator.
- Deferred: a GitHub PR-review workflow. It would add shell scripts, a tmux popup, and a Neovim review module. It depends on the tmux setup.

## Check the config

```bash
nvim --headless "+qa"
```

The command exits 0 and prints nothing when the config loads.
