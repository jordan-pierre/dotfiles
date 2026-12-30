# Tmux Configuration

Minimal tmux setup for use with ghostty, optimized for macOS.

## Keybindings

The prefix is `Ctrl+a`. Press it, then the key. Ctrl+a sends the prefix to the shell when pressed twice. Defined in `tmux.conf`.

### Pane Navigation
- `Ctrl+h/j/k/l` → Move between Neovim splits and tmux panes (no prefix, via vim-tmux-navigator)
- `prefix` + `o` → Next pane
- `prefix` + `s` → Side-by-side split
- `prefix` + `v` → Stacked split
- `prefix` + `x` → Close pane (confirmation popup)
- `prefix` + `z` → Zoom or unzoom the pane

### Pane Resizing
- `prefix` + `H/J/K/L` → Resize pane (5 cells per press, repeatable)
- `prefix` + `Shift+Arrow` → Resize pane (5 cells per press, repeatable)

### Window Management
- `prefix` + `c` → New window in the current path
- `prefix` + `Ctrl+n` or `prefix` + `Ctrl+Right` → Next window (repeatable)
- `prefix` + `Ctrl+p` or `prefix` + `Ctrl+Left` → Previous window (repeatable)
- `prefix` + `w` → Close window (confirmation popup)

### Popups and pickers
- `prefix` + `C-s` → Session picker
- `prefix` + `C-w` → Window picker
- `prefix` + `i` → Unread agent chats
- `prefix` + `h` → All agent chats
- `prefix` + `P` → Shell popup in the current path
- `prefix` + `r` → Reload `tmux.conf`

## Common Workflows

### Quick IDE Layout
When you want a 3-pane layout (editor + shell + tools):

```bash
# Option 1: Use the helper function (from anywhere)
tmux_ide ~/my-project

# Option 2: Manual (from within tmux)
prefix + s  # split side by side
prefix + v  # split stacked
# Rearrange as needed
```

### Navigate Between Panes
```bash
Ctrl+h  # move left (Neovim splits too)
Ctrl+j  # move down
Ctrl+k  # move up
Ctrl+l  # move right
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

The status line and pane colors use Catppuccin Mocha hex values, set directly in the Colors section of `tmux.conf`. The `themes/` folder holds other tmux theme files that `tmux.conf` does not load.

## Agent chat picker

Lists Claude Code and pi chats, one row per chat, with state, agent, session, title, and path.

- `prefix` + `h`: all chats. `prefix` + `i`: unread chats only.
- `/` searches titles. `?` searches prompt bodies and the summaries. `esc` clears the search.
- In search mode the prompt shows `/` or `?`. Otherwise it shows `>`.
- `s` toggles this session only. `C` and `P` filter by agent. `Tab` shows closed chats.
- `y` copies the chat id. `Enter` jumps to a live chat or restores a closed one.

Scripts in `scripts/`:

- `agent-chats.sh`: the picker.
- `agent-lib.sh`: helpers shared by the scripts: transcript lookup, prompt extraction, metrics.
- `agent-summarize.sh`: writes search keywords for chats. Runs every 10 minutes through launchd. It needs Ollama running locally with the model in `AGENT_SUMMARY_MODEL` (default `qwen3.5:9b`). Keywords that don't appear in the prompt text are dropped. Shell does everything except the model call.
- `agent-metrics.sh`: `report` prints job and picker timings. `eval` runs the search test set in `~/.cache/agent-chats/search-eval.tsv` and scores the ranks.
- `agent-chat-state.sh`: writes chat state for both agents. Claude hooks and the pi `agent-chat-state` extension call it.

Data, all in `~/.cache/agent-chats/`: keyword summaries (`<agent>/<sid>.summary`), prompt caches (`<agent>/<sid>.txt`), the job log (`summarize.log`), metrics (`metrics.jsonl`), and the search test set (`search-eval.tsv`).

Launchd job: `~/Library/LaunchAgents/com.jordan.agent-summarize.plist` runs `agent-summarize.sh` every 600 seconds. Metrics go to `metrics.jsonl`, which keeps 30 days.

## Popup colors

The border color of a popup shows what it acts on:

- Blue: panes
- Magenta: windows
- Green: sessions

The `prefix` + `,` window rename popup and the `prefix` + `C-w` window picker use magenta. The `prefix` + `C-s` session picker uses green. Popup colors are set with the `-S` option of each `display-popup` line in `tmux.conf`.

## Design decisions

| Decision | Rationale |
|----------|-----------|
| vim-tmux-navigator with an `is_vim` check | Ctrl+hjkl moves across Neovim splits and tmux panes. Tmux passes the key to Neovim when Neovim runs in the pane |
| `C-n` and `C-p` cycle windows | Separate from Ctrl+hjkl pane moves. Repeatable after the prefix |
| Vi copy mode (`mode-keys vi`) | Matches Vim keys |
| `C-a` prefix | Easy to reach after Caps Lock is mapped to Ctrl. `C-a` sends the prefix to the shell for readline |
| `s` and `v` split in the current directory | Splits are more frequent than session switching |
| `prefix` + `P` display popup | Opens a shell in the current directory |
| `prefix` + `C-s` session picker | Opens session choices in a popup |
| `prefix` + `C-w` window picker | Opens the session's windows in a popup with a pane preview, like the session picker |
| `prefix` + `w` closes the window after a confirmation popup | Closes all panes in the window. Matches the `x` pane close |
| `prefix` + `x` closes a pane after a confirmation popup | Safer than a plain kill-pane |
| Mouse on | `set -g mouse on`, to pair with Neovim's mouse setting |
| `tmux-256color` terminal type | Remote hosts need the matching terminfo entry |

## Deferred

- Status bar scripts, such as weather and battery. The plugins tmux-sensible, tmux-resurrect, and tmux-continuum are already loaded.
- A GitHub PR-review workflow. It would add shell scripts and a `prefix` + `g` popup. It depends on the Neovim setup.
