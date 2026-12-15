# Neovim Build Plan: Core IDE Setup

**Scope:** Minimal, focused IDE for Python development with LSP (ty), formatting (ruff), completions (blink), Treesitter syntax, git integration, and worktree management. No tmux or PR-review dependencies yet.

**Architecture:** One lazy.nvim plugin file per plugin. Lean init.lua. All settings in vim-options.lua or plugin-specific configs.

**Target:** Neovim 0.12.6, opaque backgrounds (transparency added later).

---

## Phases & Files

### Phase 1: Foundation (2 files)

1. **`init.lua`** (10 lines)
   - Load vim-options
   - Bootstrap lazy.nvim (auto-install on first run)
   - Set leader key to space
   - Lazy-load plugins from `lua/plugins/`

2. **`lua/vim-options.lua`** (global settings)
   - **Tabs:** 4 spaces, soft tabs (`expandtab`, `shiftwidth=4`, `tabstop=4`)
   - **Search:** case-insensitive unless uppercase typed
   - **UI:** line numbers, relative line numbers, wrap lines, hide list chars
   - **Crosshair cursor:** `cursorline` enabled (underline), `cursorcolumn` enabled (subtle highlight)
   - **Mouse:** `vim.o.mouse = "a"` (enable mouse in all modes)
   - **Undo:** persistent undo (`undofile`, `undodir=~/.config/nvim/undo`)
   - **Performance:** reduce redraw frequency, lazy redraw on macros
   - **Format on save:** enabled via conform (see Phase 3)
   
   **Keybindings (vim-options):**
   - Leader: `<Space>`
   - `<leader>wn` – Save without formatting (sets buffer flag, then writes)
   - `<leader>wf` – Explicit format + save (calls conform, then writes)

---

### Phase 2: LSP Foundation (1 file)

3. **`lua/plugins/lspconfig.lua`** (nvim-lspconfig + mason + mason-lspconfig + mason-tool-installer)
   
   **Dependencies (lazy.nvim auto-installs):**
   - nvim-lspconfig
   - mason.nvim
   - mason-lspconfig.nvim
   - mason-tool-installer.nvim (for non-LSP tools like ruff)
   
   **Setup sequence (critical):**
   1. `mason.setup()` – Initialize server installer
   2. `mason-lspconfig.setup({ ensure_installed = { "ty" } })` – Auto-installs ty LSP, auto-enables it
   3. `mason-tool-installer.setup({ ensure_installed = { "ruff" } })` – Auto-installs ruff (linter/formatter, not LSP)
   4. Custom config via `vim.lsp.config('ty', {...})`
   
   **Servers & Tools:**
   - **ty** (Astral's Python type checker) – LSP server, auto-managed by mason-lspconfig
   - **ruff** (Astral's linter) – Tool (not LSP), auto-installed by mason-tool-installer, used by nvim-lint + conform
   
   **Shared on_attach callback** (applied to all LSP servers):
   - `gd` – Go to definition
   - `gr` – Go to references
   - `K` – Hover docs
   - `<leader>rn` – Rename symbol
   - `<leader>ca` – Code actions
   
   **Pattern:** `vim.lsp.config()` + `vim.lsp.enable()` (Neovim 0.12 standard, not old `lspconfig.server.setup()`)
   
   **Auto-enabling:** mason-lspconfig handles auto-enable for ty; don't call `vim.lsp.enable()` manually.

---

### Phase 3: Formatting & Linting (2 files)

4. **`lua/plugins/conform.lua`** (conform.nvim)
   
   **Purpose:** Format code on save (replaces deprecated none-ls).
   
   **Dependencies:** conform.nvim
   
   **Formatters by filetype:**
   - Python: `ruff format`
   - JavaScript/TypeScript: `prettier`
   - Lua: `stylua`
   - Add more as needed
   
   **Format on save:**
   - Enabled by default via `format_on_save`
   - Callback checks buffer flag `_skip_format_next_write` (set by `<leader>wn`)
   - Falls back to LSP if formatter not found
   - `timeout_ms = 500` prevents hanging on slow formatters
   
   **Keybindings:**
   - `<leader>f` – Format current buffer (manual)
   - `<leader>wf` – Format + save (calls conform, then `:w`)
   - `<leader>wn` – Save without formatting (sets flag, then `:w`, clears flag)

5. **`lua/plugins/nvim-lint.lua`** (nvim-lint)
   
   **Purpose:** Lint code after save (replaces deprecated none-ls linting).
   
   **Dependencies:** nvim-lint
   
   **Linters by filetype:**
   - Python: `ruff check`
   - JavaScript/TypeScript: `eslint`
   - Add more as needed
   
   **Trigger:** Autocmd on `BufWritePost` (after file save).
   
   **Diagnostics:** Uses vim.diagnostic API (not `:Lint` command; check `:checkhealth` to verify).

---

### Phase 4: Completions & Snippets (2 files)

6. **`lua/plugins/blink.lua`** (blink.cmp)
   
   **Purpose:** Fast code completion.
   
   **Dependencies:** blink.cmp
   
   **Setup:**
   - Preset keymaps: `"default"` (standard Enter/Ctrl-Space behavior)
   - LSP sources: auto-discovered (no manual configuration)
   - **Snippet integration:** `snippets.preset = "luasnip"` (uses LuaSnip for expansion)
   
   **Features:** Completion menu, fuzzy matching, LSP integration, snippet expansion.

7. **`lua/plugins/luasnip.lua`** (LuaSnip + friendly-snippets)
   
   **Purpose:** Snippet engine + library.
   
   **Dependencies:** LuaSnip, friendly-snippets
   
   **Setup:**
   - Load `friendly-snippets` on startup
   - Register with blink.cmp via `snippets.preset = "luasnip"` (configured in blink.lua)
   
   **Provides:** Common snippets for Python, JavaScript, Lua, etc.

---

### Phase 5: Syntax Highlighting (1 file)

8. **`lua/plugins/treesitter.lua`** (nvim-treesitter)
   
   **Context:** Neovim 0.12 includes treesitter highlighting for 7 built-in languages (C, Lua, Markdown, Vim, etc.). Python is NOT in the built-in list.
   
   **Decision:** Install nvim-treesitter for Python support only (minimal footprint).
   
   **Dependencies:** nvim-treesitter, tree-sitter CLI 0.26.1+ (e.g., `brew install tree-sitter` on macOS)
   
   **Setup:**
   - `require("nvim-treesitter").install("python")` – Install Python parser on startup
   - FileType autocmd for Python: `vim.treesitter.start()` – Highlight Python files
   
   **Config:**
   - Highlighting enabled
   - Disable on large files (>100KB) to avoid slowdown

---

### Phase 6: UI & Navigation (4 files)

**Note:** tmux pane navigation (`nvim-tmux-navigation`) is deferred to the separate tmux setup plan.

9. **`lua/plugins/neo-tree.lua`** (neo-tree.nvim)
   
   **Purpose:** File explorer sidebar.
   
   **Dependencies:** neo-tree.nvim
   
   **Keybinding:** `<leader>e` – Toggle sidebar
   
   **Features:** Browse files, preview, open in splits.

10. **`lua/plugins/telescope.lua`** (telescope.nvim)
    
    **Purpose:** Fuzzy finder for files, buffers, grep.
    
    **Dependencies:** telescope.nvim, plenary.nvim
    
    **Keybindings:**
    - `<leader>ff` – Find files
    - `<leader>fg` – Live grep (search text in repo)
    - `<leader>fb` – Switch buffers
    - `<leader>fh` – Help tags
    
    **Features:** Fuzzy search with preview pane, multiple pickers.

11. **`lua/plugins/gitsigns.lua`** (gitsigns.nvim)
    
    **Purpose:** Git diff markers in line number gutter.
    
    **Dependencies:** gitsigns.nvim
    
    **Features:**
    - Shows added/modified/deleted lines in gutter
    - Keybindings (configured in gitsigns' on_attach callback, independent of LSP):
      - `<leader>ghp` – Preview hunk inline
      - `]h` / `[h` – Next/previous hunk
      - `<leader>ghd` – Diff file
    
    **Integration:** Used by PR-review workflow (Plan C, deferred).

12. **`lua/plugins/vim-fugitive.lua`** (vim-fugitive)
    
    **Purpose:** Git commands.
    
    **Dependencies:** vim-fugitive
    
    **Usage:** `:Git` (+ any git subcommand), `:GBrowse`, `:Git blame`, etc.

---

### Phase 7: Worktree Management (2 files)

13. **`lua/plugins/git-worktree.lua`** (git-worktree.nvim + telescope)
    
    **Purpose:** Show current git worktree + switch between them (for agent work outside PR-review).
    
    **Dependencies:** calebdw/git-worktree.nvim, plenary.nvim, telescope.nvim
    
    **Features:**
    - Telescope picker: list all local git worktrees
    - Switch worktree (changes directory in nvim)
    - Create/delete worktrees
    - Hooks for custom actions on switch
    
    **Keybinding:** `<leader>gw` – Open worktree picker

14. **`lua/plugins/lualine.lua`** (lualine)
    
    **Purpose:** Statusline with mode, file, git info, diagnostics, and current worktree.
    
    **Dependencies:** lualine.nvim
    
    **Statusline sections:**
    - **Left:** mode (normal/insert/visual), file name, modified flag
    - **Middle:** empty (or custom content)
    - **Right:** worktree name (e.g., "⎇ agent-task-123"), git branch, diagnostics count
    
    **Custom component:** Worktree detection via `git rev-parse --show-toplevel` (cached, not every redraw).

---

### Phase 8: Theme (1 file)

15. **`lua/plugins/catppuccin.lua`** (catppuccin)

15. **`lua/plugins/catppuccin.lua`** (catppuccin)
    
    **Purpose:** Color scheme.
    
    **Dependencies:** catppuccin
    
    **Config:**
    - Variant: `mocha` (dark, pleasant, readable)
    - `transparent = false` (opaque backgrounds for now)
    - Integrations: lualine, telescope, gitsigns, neo-tree (auto-enabled)
    
    **Crosshair cursor highlighting:**
    - Cursorline: underline (always on)
    - Cursorcolumn: subtle background (dim gray, doesn't obscure text)
    - Implemented in vim-options.lua via `vim.api.nvim_set_hl()` for both light/dark modes

---

### Phase 8.5: Visual Enhancements (3 files)

16. **`lua/plugins/scrollbar.lua`** (nvim-scrollbar)
    - Scrollbar on right edge with git/diagnostic indicators
    - Shows warning/error/info/hint markers
    - Git add/change/delete indicators
    - Keybinding: none (always visible)

17. **`lua/plugins/indent-blankline.lua`** (indent-blankline)
    - Vertical indent guides (thin lines showing indentation levels)
    - Scope highlighting (shows bracket pairs)
    - Smart indent cap (doesn't break on empty lines)

18. **`lua/vim-options.lua` update**
    - Enable `vim.opt.list = true` (show whitespace)
    - Configure `listchars` to display tabs (▸), spaces (·), trailing spaces, etc.

---

## File Structure

```
~/.config/nvim/
├── init.lua                          # Entry point
├── lua/
│   ├── vim-options.lua               # Global settings + mouse support
│   └── plugins/
│       ├── lspconfig.lua             # LSP + ty + ruff (Phase 2)
│       ├── conform.lua               # Formatting (Phase 3)
│       ├── nvim-lint.lua             # Linting (Phase 3)
│       ├── blink.lua                 # Completions (Phase 4)
│       ├── luasnip.lua               # Snippets (Phase 4)
│       ├── treesitter.lua            # Python syntax (Phase 5)
│       ├── neo-tree.lua              # File browser (Phase 6)
│       ├── telescope.lua             # Fuzzy finder (Phase 6)
│       ├── gitsigns.lua              # Git gutters (Phase 6)
│       ├── vim-fugitive.lua          # Git commands (Phase 6)
│       ├── git-worktree.lua          # Worktree switcher (Phase 7)
│       ├── lualine.lua               # Statusline (Phase 7)
│       └── catppuccin.lua            # Color scheme (Phase 8)
```

**Total neovim files:** 15 files (~280-350 lines of lua)

---

## Implementation Sequence

1. **Phase 1 – Foundation**
   - Create `init.lua`, `lua/vim-options.lua` (including mouse support)
   - Test: nvim opens, settings visible, mouse works

2. **Phase 2 – LSP**
   - Create `lua/plugins/lspconfig.lua`
   - Test: `:checkhealth vim.lsp` shows ty attached, `:Mason` shows ty + ruff installed

3. **Phase 3 – Formatting & Linting**
   - Create `lua/plugins/conform.lua`, `lua/plugins/nvim-lint.lua`
   - Test: Save Python file → auto-formats, save again → no re-format, `<leader>wn` saves without formatting

4. **Phase 4 – Completions**
   - Create `lua/plugins/blink.lua`, `lua/plugins/luasnip.lua`
   - Test: Ctrl-Space in code → completion menu, type snippet → expands

5. **Phase 5 – Syntax**
   - Create `lua/plugins/treesitter.lua`
   - Test: Open Python file → syntax highlighting visible

6. **Phase 6 – UI Navigation**
   - Create `lua/plugins/neo-tree.lua`, `lua/plugins/telescope.lua`, `lua/plugins/gitsigns.lua`, `lua/plugins/vim-fugitive.lua`
   - Test: `<leader>e` opens sidebar, `<leader>ff` finds files, gitsigns shows in gutter, `:Git blame` works

7. **Phase 7 – Worktrees**
   - Create `lua/plugins/git-worktree.lua`, `lua/plugins/lualine.lua`
   - Test: `<leader>gw` opens worktree picker, statusline shows current worktree name

8. **Phase 8 – Theme**
   - Create `lua/plugins/catppuccin.lua`
   - Test: Color scheme loads, all highlights readable, crosshair visible, mouse interactions work

9. **Phase 8.5 – Visual Enhancements**
   - Update `lua/vim-options.lua`: enable list + configure listchars
   - Create `lua/plugins/scrollbar.lua` – scrollbar with git/diagnostic indicators
   - Create `lua/plugins/indent-blankline.lua` – indent guides + scope highlighting
   - Test: Scrollbar visible on right with colors, indent guides show, whitespace visible (tabs as ▸, spaces as ·)

---

## Key Design Decisions

| Decision | Rationale |
|----------|-----------|
| **blink.cmp** | Fast completion with minimal config |
| **conform + nvim-lint** | Replaces deprecated none-ls; better maintainability |
| **vim.lsp.config() pattern** | Neovim 0.12 standard |
| **mason-tool-installer for ruff** | Auto-installs non-LSP tools; ty handled by mason-lspconfig |
| **Minimal treesitter** | Python only; built-in handles common languages |
| **Format on save by default** | `<leader>wn` to skip via buffer flag (safe, not `:w!` force) |
| **One file per plugin** | Scales well, easy to enable/disable |
| **Worktrees in core plan** | Used outside PR-review workflow (agent work) |
| **calebdw/git-worktree.nvim** | Most widely used fork; stable |
| **Mouse support enabled** | `vim.o.mouse = "a"` in Phase 1 for all modes |

---

## Deferred: Future Plans

### Plan B: Tmux Setup
**See [TMUX_PLAN.md](TMUX_PLAN.md) for detailed phases.**

- Configure `~/.tmux.conf` with C-a prefix, window cycling, pane resizing, status bar
- Install vim-tmux-navigator plugin (works in Vim, Neovim, and Tmux panes)
- Enable tmux mouse support: `set -g mouse on` (works with Neovim's `mouse = "a"`)
- Test seamless Ctrl+hjkl navigation across Neovim splits ↔ Tmux panes
- **Depends on:** Neovim core (Plan A) complete
- **Phases:** B.1–B.8 (prerequisite testing → theme)

### Plan C: GitHub PR-Review Workflow
- Shell scripts (Module A): `prdiff`, `prco`, `prreview`, `prsubmit`, `prclean` → `~/bin/`
- GitHub popup (Module D): `pr-popup` script + tmux binding (`prefix + g`)
- PR review integration in nvim: `lua/util/pr_review.lua` + `lua/plugins/pr-review.lua` + diffview/gitsigns keybindings
- zsh alias (Module E): `prs` → `gh pr list`
- Token config (Module B, optional): `~/.config/prr/config.toml`
- **Depends on:** Neovim core (Plan A) + Tmux setup (Plan B) complete

---

## Testing Checklist

- [ ] Phase 1: nvim opens, settings applied, mouse works in all modes
- [ ] Phase 2: LSP servers running, `:checkhealth vim.lsp` shows ty attached
- [ ] Phase 3: Format on save works, `<leader>wn` skips formatting, linting shows diagnostics
- [ ] Phase 4: Completion menu appears, snippets expand
- [ ] Phase 5: Python syntax highlighting visible
- [ ] Phase 6: File browser, telescope, gitsigns, git commands work
- [ ] Phase 7: Worktree picker works, statusline shows worktree name
- [ ] Phase 8: Color scheme loads, all highlights readable, crosshair visible, mouse interactions work
- [ ] Full workflow: Open Python file → auto-format → type code → completion → lint/format on save

