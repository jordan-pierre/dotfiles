# Tmux Configuration Plan

**Scope:** Minimal, productive tmux setup with C-a prefix, Ctrl+hjkl seamless pane navigation (via vim-tmux-navigator for Vim/Neovim/Shell), window cycling, repeatable pane resizing, and visual prefix indicator.

**Architecture:** Single `~/.tmux.conf` file (keep it flat; tmux configs don't need modularization).

**Target:** Tmux 3.8 on Ghostty, truecolor + mouse enabled, custom color palette based on Catppuccin mocha.

**Prerequisites (test during implementation):**
- Test modified key sequences (Ctrl+Arrow, Shift+Arrow) in Ghostty + tmux (test early in Phase B.1)

---

## Configuration Phases

### Phase B.1: Core Settings & Prefix (1 file)

**`~/.tmux.conf` — Section 1: Base Configuration**

- **Prefix key:** `set -g prefix C-a` (unbind C-b)
- **Send-prefix:** `bind C-a send-prefix` (allows Ctrl-a passthrough to programs like readline)
- **Command delay:** `set -s escape-time 10` (10ms; adjust per Ghostty testing)
- **Terminal colors:** `set -g default-terminal "tmux-256color"` (verify Ghostty truecolor support separately)
- **History:** `set -g history-limit 10000`
- **Mouse support:** `set -g mouse on` (works with nvim's `mouse = "a"`; test after B.1)
- **Focus events:** `set -g focus-events on` (helps with file change detection in nvim)
- **Repeat time:** `set -g repeat-time 1000` (window cycling & pane resize repeatable for 1s)
- **Index bases:** `set -g base-index 1`, `setw -g pane-base-index 1` (1-based indexing)
- **Display time:** `set -g display-panes-time 2000` (2s for pane numbers on pane switching)
- **Renumber windows:** `set -g renumber-windows on` (optional; keeps window numbers contiguous)
- **Clipboard (macOS):** `set -g set-clipboard on` + copy-mode binding (y to copy; handled in Section 2)
- **Visual design:** Use `window-style`/`window-active-style` for inactive pane dimming (see Phase B.7)

---

### Phase B.2: Seamless Pane Navigation — vim-tmux-navigator Integration (3 files)

**`~/.tmux.conf` — Section 2: Pane Navigation (with conditional bindings)**

**Install vim-tmux-navigator in editors:**

**Neovim:**
- Add `lua/plugins/vim-tmux-navigator.lua` (depends: vim-tmux-navigator)
- Plugin intercepts Ctrl+hjkl, checks for Neovim splits first, then sends command to tmux

**Vim (if used):**
- Install vim-tmux-navigator via plugin manager (same Ctrl+hjkl behavior)

**Tmux conditional bindings (required):**
vim-tmux-navigator needs tmux-side bindings that detect editor panes vs. shell panes. Add to `~/.tmux.conf`:

```bash
# vim-tmux-navigator conditional bindings
is_vim="ps -o state= -o comm= -t '#{pane_tty}' | grep -iqE '^[^TXZ ]+ +(\\S+\\/)?g?(view|n?vim?x?)(diff)?$'"
bind-key -n C-h if-shell "$is_vim" 'send-keys C-h' 'select-pane -L'
bind-key -n C-j if-shell "$is_vim" 'send-keys C-j' 'select-pane -D'
bind-key -n C-k if-shell "$is_vim" 'send-keys C-k' 'select-pane -U'
bind-key -n C-l if-shell "$is_vim" 'send-keys C-l' 'select-pane -R'
```

**Result:** Seamless Ctrl+hjkl navigation:
- In Neovim/Vim: move among splits, cross into tmux panes at edges
- In Shell/other: move directly among tmux panes
- Plugin + tmux bindings work together

**Why:** vim-tmux-navigator in editors needs tmux to recognize Vim panes vs. shell panes. Conditional bindings forward Ctrl+hjkl to editors when appropriate, otherwise call select-pane.

---

### Phase B.3: Key Bindings — Window Cycling (1 file; renumbered from B.3)

**`~/.tmux.conf` — Section 2 (continued)**

**Design:** Use distinct keys for window cycling to avoid conflicts with vim-tmux-navigator's Ctrl+hjkl.

**Bindings (all prefix-scoped: C-a C-n, C-a C-p, etc.):**
- `bind -r C-n select-window -t :+` (prefix + C-n, then repeat C-n; cycle to next window)
- `bind -r C-p select-window -t :-` (prefix + C-p, then repeat C-p; cycle to previous window)
- `bind -r C-Right select-window -t :+` (arrow key parity — optional, test first)
- `bind -r C-Left select-window -t :-` (arrow key parity — optional, test first)

**Deliberate design choice:** All bindings are prefix-scoped (not global `-n` flag), to avoid conflicts with shell/readline (e.g., Ctrl-n in bash = next history line).

**Note on C-l:** vim-tmux-navigator uses Ctrl+l for pane navigation. Do NOT bind C-l to window cycling—it creates ambiguity and breaks the editor integration.

**Why:** C-n/C-p are mnemonically clear (next/previous), repeatable for sequential window switching, and don't conflict with vim-tmux-navigator.

---

### Phase B.4: Key Bindings — Pane Resizing (1 file)

**`~/.tmux.conf` — Section 2 (continued)**

**Design:** Prefix + Shift+hjkl to resize panes with repeat flag. Optional: Shift+Arrow keys for parity.

**Bindings:**
- `bind -r H resize-pane -L 5` (resize left by 5 cells, repeatable)
- `bind -r J resize-pane -D 5` (resize down by 5 cells, repeatable)
- `bind -r K resize-pane -U 5` (resize up by 5 cells, repeatable)
- `bind -r L resize-pane -R 5` (resize right by 5 cells, repeatable)
- `bind -r S-Left resize-pane -L 5` (arrow key parity — optional, test first)
- `bind -r S-Down resize-pane -D 5` (optional)
- `bind -r S-Up resize-pane -U 5` (optional)
- `bind -r S-Right resize-pane -R 5` (optional)

**Note:** Shift+Arrow may not work reliably in all terminals. Test before enabling; adjust or remove if conflicts arise.

**Why:** Capital letters map naturally to Shift+hjkl; repeatable for continuous resizing without retyping.

---

### Phase B.5: Key Bindings — Standard Operations & Copy Mode (1 file)

**`~/.tmux.conf` — Section 2 (continued)**

**Bindings (prefix + key):**
- `bind -N "Side-by-side split" 's' split-window -h -c "#{pane_current_path}"` (replaces tmux default: choose-session)
- `bind -N "Stacked split" 'v' split-window -v -c "#{pane_current_path}"`

**Design note:** `s` replaces tmux's default session chooser. You still have `prefix + S` for choose-tree (session picker) in Phase B.5, so this is a deliberate tradeoff in your favor (splits are frequent, session switching less so).
- `bind -N "Toggle pane zoom" 'z' resize-pane -Z`
- `bind -N "Close pane" 'x' confirm-before -p "kill pane? (y/n)" kill-pane` (with confirmation)
- `bind -N "New window" 'c' new-window -c "#{pane_current_path}"`
- `bind -N "Choose buffer" 'b' choose-buffer -Z`
- `bind -N "Next pane" 'o' select-pane -t :.+` (tmux default: move to next pane)
- `bind -N "Display popup" 'P' display-popup -E -c "#{pane_current_path}" -h 50% -w 50%` (popup with current directory; closes on shell exit)
- `bind -N "Choose session" 'S' choose-tree -Zs` (note: s is taken for split; use S for session)
- `bind -N "List windows" 'w' list-windows`
- `bind -N "Command mode" ':' command-prompt`
- `bind -N "Reload config" 'r' source-file ~/.tmux.conf \; display "Config reloaded"`

**Design notes:**
- `o` retained for next-pane (tmux default), not overridden by popup
- `P` (uppercase) for popup to avoid conflict
- `S` (uppercase) for choose-session, since `s` is side-by-side split
- Pane destruction requires confirmation (safer UX)

**Copy mode (vi keybindings):**
- **Enter copy mode:** `prefix + [` (tmux default; shows selection mode)
- `setw -g mode-keys vi` (use vi keys in copy-mode)
- `bind -T copy-mode-vi 'v' send-keys -X begin-selection` (v to start selection)
- `bind -T copy-mode-vi 'y' send-keys -X copy-pipe-and-cancel "pbcopy"` (y copies to macOS clipboard)
- **Paste:** `prefix + p` (tmux default; pastes from internal buffer)

**Clipboard strategy:**
- `set -g set-clipboard on` permits applications inside tmux to write through OSC 52 (intentional, not redundant)
- `copy-pipe-and-cancel "pbcopy"` is primary workflow for explicit y in copy-mode
- Together: explicit y works + OSC 52 works = flexible clipboard integration

**Testing:**
- Test mouse scrolling + selection with both `tmux mouse on` and `nvim mouse = "a"` enabled
- Test y in copy-mode copies to macOS clipboard
- Test paste outside tmux works

**Why:** Vim convention (s/v for split); vi copy-mode matches editor muscle memory; no shift required on QWERTY; -N adds descriptions to prefix-help.

---

### Phase B.6: Status Bar Configuration (1 file)

**`~/.tmux.conf` — Section 3: Status Bar**

**Initial settings (show everything, then trim):**
- `set -g status-position top`
- `set -g status on`
- `set -g status-interval 5` (update every 5s)
- `set -g status-justify centre` (center window list)
- `set -g status-left-length 50`
- `set -g status-right-length 100`

**Status bar layout (left | center | right):**
1. **Left:** Session name (bold), prefix indicator (amber when active)
2. **Center:** Window list (centered; active windows highlighted, inactive dimmed)
3. **Right:** Date, time, system info

**Concrete status bar configuration:**

**status-left** (prefix indicator + session name):
```
set -g status-left '#{?client_prefix,#[fg=#F9E2AF,bg=#3a3a3a,bold][PREFIX]#[default] ,}#S '
```
Shows `[PREFIX]` in amber when prefix is active; blank otherwise, followed by session name.

**status-right** (simple format, expandable later):
```
set -g status-right '%H:%M'
```
Shows time in HH:MM format. Avoid adding system info (weather, battery) initially to prevent status-refresh performance issues.

**window-status-format** (inactive window):
```
set -g window-status-format '#[fg=#585b70]#W#{?window_zoomed_flag, 🔍,}'
```
Dim gray text; shows zoom indicator if pane is zoomed.

**window-status-current-format** (active window):
```
set -g window-status-current-format '#[fg=#89b4fa,bold]#W#{?window_zoomed_flag, 🔍,}'
```
Blue, bold text; shows zoom indicator.

---

### Phase B.7: Color Scheme & Theming (1 file)

**`~/.tmux.conf` — Section 4: Theme**

**Pane dimming strategy (full coverage):**

`window-style` can dim shell panes, but Neovim redraws its own UI and defeats it. For reliable dimming across all pane types:

1. **Tmux-side:** Apply `window-style`/`window-active-style` (helps with shell panes)
2. **Neovim-side:** Add FocusLost/FocusGained handling to dim when Neovim's pane loses tmux focus

**Neovim dimming (add to `lua/vim-options.lua`):**
```lua
vim.api.nvim_create_autocmd("FocusLost", {
  callback = function()
    vim.opt.background = "dark"
    require("catppuccin").setup({ transparent_background = true })
    vim.cmd.colorscheme("catppuccin")
  end,
})

vim.api.nvim_create_autocmd("FocusGained", {
  callback = function()
    vim.opt.background = "light"  -- or keep "dark" if you prefer
    require("catppuccin").setup({ transparent_background = false })
    vim.cmd.colorscheme("catppuccin")
  end,
})
```

This dims Neovim when its tmux pane loses focus and restores it when focus returns. Adjust the dimming strategy (background toggle, transparency, custom colorscheme) to your preference.

**Note:** Using custom color palette based on Catppuccin Mocha (not the Catppuccin tmux plugin; can add plugin later if desired).

**Colors (Catppuccin Mocha-inspired):**
- Background: `#1e1e2e`
- Foreground: `#cdd6f4`
- Blue (active): `#89b4fa`
- Amber (prefix): `#f9e2af` (user preference over red)
- Green (positive): `#a6e3a1`
- Red (alerts): `#f38ba8`
- Gray (inactive): `#585b70`

**Status bar colors:**
- Background: `#313244` (dark gray)
- Foreground: `#cdd6f4` (light text)

**Inactive pane dimming (visual hierarchy):**
- `window-style`: muted colors for inactive panes (fg=#585b70, bg=#1e1e2e)
- `window-active-style`: normal colors for active pane (fg=#cdd6f4, bg=#1e1e2e)

**Pane borders (always visible, can be subdued):**
- Tmux panes always have separators; you can only control their color
- `pane-border-style`: subdued color for inactive pane separators (fg=#313244)
- `pane-active-border-style`: subtle color for active pane separator (fg=#313244)
- Both are dim; focus is on dimming the pane content (via window-style), not the borders

**Implementation:**
```
set -g status-bg "#313244"
set -g status-fg "#cdd6f4"
set -g window-style "fg=#585b70,bg=#1e1e2e"
set -g window-active-style "fg=#cdd6f4,bg=#1e1e2e"
set -g pane-border-style "fg=#313244"
set -g pane-active-border-style "fg=#313244"
```

---


---

## File Structure

```
~/.tmux.conf
  ├── Section 1: Base Configuration
  │   └── Prefix, escape time, history, mouse, shell, display
  ├── Section 2: Key Bindings
  │   ├── Pane navigation (vim-tmux-navigator)
  │   ├── Window cycling (C-n/C-p repeatable)
  │   ├── Pane resizing (H/J/K/L repeatable)
  │   └── Standard operations (split, close, reload, popup)
  ├── Section 3: Status Bar
  │   ├── Status bar layout (left/middle/right)
  │   ├── Prefix indicator (amber)
  │   └── Window list styling
  └── Section 4: Theme & Colors
      ├── Catppuccin Mocha palette
      ├── Status bar colors
      └── Window dimming (inactive panes)
```

**Total:** ~1 file (~100-130 lines of tmux config)

---

## Implementation Sequence

1. **Phase B.1 – Base Configuration**
   - Create `~/.tmux.conf` with prefix, settings, colors (omit special terminal overrides)
   - Test: `tmux source ~/.tmux.conf` (no errors)
   - Test (now): Truecolor inside tmux: `printf '\x1b[38;2;255;0;0mRed\x1b[0m'` (red text); better test: gradient `for i in {0..255}; do printf "\x1b[38;2;$(((i*255)/255));0;$((255-i))mX"; done`
   - Test (now): Mouse: Create pane, click, verify focus changes
   - Test (now): Modified keys: Verify Ctrl+Arrow and Shift+Arrow work in tmux
   - **SSH note:** If you SSH to remote hosts, ensure they have `tmux-256color` terminfo entry. Locally, `tmux-256color` is available by default.
   - Adjust escape-time if needed based on results

2. **Phase B.2 – Seamless Pane Navigation (vim-tmux-navigator)**
   - Add vim-tmux-navigator plugin to Neovim config: `lua/plugins/vim-tmux-navigator.lua`
   - Add conditional tmux bindings to `~/.tmux.conf` (detect Vim/Neovim vs. shell)
   - Test: Ctrl+hjkl navigation from shell pane → should select tmux panes
   - Test: Ctrl+hjkl in Neovim → should move splits and cross into tmux panes

3. **Phase B.3 – Window Cycling**
   - Add C-n / C-p repeatable bindings (NOT C-l)
   - Test: Create windows, cycle with C-n/C-p, hold to repeat

4. **Phase B.4 – Pane Resizing**
   - Add H/J/K/L repeatable bindings
   - Test: Create panes, resize with Shift+hjkl (hold to repeat)

5. **Phase B.5 – Standard Operations & Copy Mode**
   - Add split (s/v for side-by-side/stacked), close (x), reload (r), popup (o), buffer (b)
   - Add vi copy-mode bindings (v for selection, y for copy-to-pbcopy)
   - Test (now): Create/close panes, open popup with `prefix + o`
   - Test (now): Copy text in copy-mode with y, paste outside tmux

6. **Phase B.6 – Status Bar**
   - Configure left/center/right sections with centered window list
   - Add prefix indicator with conditional amber color
   - Add window-status-format and window-status-current-format
   - Test: Press prefix, see amber indicator; check window list is centered

7. **Phase B.7 – Theme**
   - Apply window-style/window-active-style for inactive pane dimming
   - Test: Colors load, inactive panes are dimmed, active pane is bright

---

## Key Design Decisions

| Decision | Rationale |
|----------|-----------|
| **vim-tmux-navigator + conditional tmux bindings** | Plugin in editors + tmux-side detection (is_vim) forward keys appropriately; required for cross-pane nav |
| **C-n/C-p for window cycling (prefix-scoped)** | Distinct from Ctrl+hjkl pane nav; repeatable; avoids shell/readline conflicts |
| **Full pane dimming (window-style + Neovim FocusLost/FocusGained)** | Tmux dims shells; Neovim detects focus loss and dims itself for comprehensive visual hierarchy |
| **vi copy-mode keys** | Matches editor muscle memory; setw -g mode-keys vi |
| **Popup binding (prefix+P)** | Quick shell access with current directory; prefix+o retained for next-pane |
| **Send-prefix binding** | Allows Ctrl-a passthrough to shell (readline, etc.) |
| **Mouse enabled both layers** | Tmux `mouse on` + Neovim `mouse = "a"` work together; test both |
| **C-a prefix** | User remapped Caps Lock → Ctrl; makes C-a ergonomic |
| **s/v splits + S for session picker** | s/v more frequent than session switching; S (uppercase) provides session access via choose-tree |
| **tmux-256color + SSH consideration** | Local default works; remote hosts need terminfo entry |
| **Confirmation for pane destruction** | Uses confirm-before (safer UX than plain kill-pane) |

---

## Testing Checklist

- [ ] Phase B.1: Config loads, no errors on `tmux source`; truecolor gradient visible; mouse clicks focus panes; Ctrl+Arrow/Shift+Arrow work
- [ ] Phase B.2: Ctrl+hjkl from shell pane selects tmux panes; Ctrl+hjkl in Neovim moves splits and crosses to panes
- [ ] Phase B.3: Window cycling with C-n/C-p works, repeatable
- [ ] Phase B.4: Pane resizing with Shift+hjkl works, repeatable, 5-cell increments
- [ ] Phase B.5: Splits (s/v), close (x with confirmation), reload (r), popup (P in current dir), buffer (b), session picker (S) all work
- [ ] Phase B.5 (copy-mode): Enter with prefix+[; select with v; copy with y→pbcopy; mouse selection works; paste with prefix+p
- [ ] Phase B.6: Status bar visible, prefix indicator shows [PREFIX] in amber when active, window list centered with zoom indicators
- [ ] Phase B.7: Inactive panes dimmed in tmux; Neovim dims when pane loses focus, brightens when focus returns
- [ ] Full workflow: Split, navigate with Ctrl+hjkl across boundaries, cycle with C-n/C-p, resize with Shift+hjkl, copy with y, test popup current directory

---

## Deferred: Future Plans

### Plan B.8+: Tmux Plugins & Enhancements
- `tpm` (Tmux Plugin Manager) for managing tmux plugins
- `tmux-sensible` for sensible defaults
- `tmux-resurrect` for session persistence
- `tmux-continuum` for auto-save sessions
- Custom status bar scripts (weather, battery, etc.)

### Plan C: GitHub PR-Review Workflow
- Shell scripts + PR popup (uses tmux new-window or split-window)
- PR review integration in nvim (unchanged)
- **Depends on:** Neovim core (Plan A) + Tmux setup (Plan B) complete
