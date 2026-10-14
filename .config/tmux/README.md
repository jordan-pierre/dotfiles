# Tmux Configuration

Minimal tmux setup for use with ghostty, optimized for macOS.

## Keybindings

All keybindings use `Cmd+Ctrl+` prefix (macOS convention). Both vim-style (hjkl) and arrow keys are supported.

### Pane Navigation
- `Cmd+Ctrl+h/j/k/l` or `Cmd+Ctrl+Arrow` → Move focus between panes
- `Cmd+Ctrl+d` → Split pane horizontally (left/right)
- `Cmd+Ctrl+D` (Shift) → Split pane vertically (top/bottom)
- `Cmd+Ctrl+x` → Close current pane
- `Cmd+Ctrl+z` → Zoom (maximize) current pane

### Pane Resizing
- `Cmd+Alt+h/j/k/l` or `Cmd+Alt+Arrow` → Resize pane (3 cells per press)

### Window/Tab Management
- `Cmd+Ctrl+t` → Create new window/tab
- `Cmd+Ctrl+n` or `Cmd+Ctrl+]` → Next window
- `Cmd+Ctrl+p` or `Cmd+Ctrl+[` → Previous window
- `Cmd+Ctrl+1-9` → Jump to window 1-9

## Common Workflows

### Quick IDE Layout
When you want a 3-pane layout (editor + shell + tools):

```bash
# Option 1: Use the helper function (from anywhere)
tmux_ide ~/my-project

# Option 2: Manual (from within tmux)
Cmd+Ctrl+d  # split right
Cmd+Ctrl+D  # split bottom
# Rearrange as needed
```

### Navigate Between Panes
```bash
Cmd+Ctrl+h  # move left
Cmd+Ctrl+j  # move down
Cmd+Ctrl+k  # move up
Cmd+Ctrl+l  # move right
```

### Rearrange Panes (tmux commands)
```bash
tmux swap-pane -s X -t Y  # swap pane IDs X and Y
tmux rotate-window        # rotate panes in current window
tmux break-pane           # move pane to new window
```

## Local Overrides

Machine-specific configuration can go in `~/.config/tmux/local.conf`, which is sourced at the end.

## Theming

Uses Catppuccin Latte (light theme). Customize colors in the "Status Line" and "Pane Borders" sections of `tmux.conf`.
