export LS_COLORS="$(vivid generate cyberdream)"

# =========================
# Load Personal Configuration
# =========================
# Source personal config (untracked file with machine-specific details)
[[ -f ~/.config/shell/personal.env ]] && source ~/.config/shell/personal.env

# =========================
# Zinit bootstrap
# =========================
ZINIT_HOME="${XDG_DATA_HOME:-${HOME}/.local/share}/zinit/zinit.git"
if [ ! -d "$ZINIT_HOME" ]; then
  mkdir -p "$(dirname "$ZINIT_HOME")"
  git clone https://github.com/zdharma-continuum/zinit.git "$ZINIT_HOME"
fi
source "${ZINIT_HOME}/zinit.zsh"

# =========================
# Plugins via Zinit
# =========================
zinit light zsh-users/zsh-syntax-highlighting
zinit light zsh-users/zsh-completions
ZSH_AUTOSUGGEST_HIGHLIGHT_STYLE='fg=245'  # mid gray; default fg=8 is unreadable on the cyberdream purple background
zinit light zsh-users/zsh-autosuggestions
zinit light Aloxaf/fzf-tab

# Oh My Zsh snippets
zinit snippet OMZP::git
zinit snippet OMZP::sudo
zinit snippet OMZP::aws
zinit snippet OMZP::kubectl
zinit snippet OMZP::kubectx
zinit snippet OMZP::command-not-found

# =========================
# Keybindings & vi mode
# =========================
bindkey -e
bindkey '\e[A' history-search-backward
bindkey '\e[B' history-search-forward
bindkey '^[w' kill-region
bindkey -v  # vi mode enabled (Starship shows ❮ in NORMAL)

# =========================
# History
# =========================
HISTSIZE=5000
HISTFILE=~/.zsh_history
SAVEHIST=$HISTSIZE
HISTDUP=erase
setopt appendhistory sharehistory
setopt hist_ignore_space hist_ignore_all_dups hist_save_no_dups hist_ignore_dups hist_find_no_dups

# Make Backspace reliable across keymaps
if [[ -t 1 ]]; then stty erase '^?'; fi
for km in emacs viins vicmd; do
  bindkey -M $km '^?' backward-delete-char
  bindkey -M $km '^H' backward-delete-char
done

# =========================
# Completion & fzf-tab styling
# =========================
fpath=("$HOME/.zsh/completions" $fpath)
fpath=(/Users/jordan.pierre/.docker/completions $fpath)
fpath+=~/.zfunc

autoload -Uz compinit bashcompinit add-zsh-hook
compinit
bashcompinit

zstyle ':completion:*' matcher-list 'm:{a-z}={A-Za-z}'
zstyle ':completion:*' list-colors "${(s.:.)LS_COLORS}"
zstyle ':completion:*' menu no
zstyle ':fzf-tab:complete:cd:*' fzf-preview 'ls --color $realpath'
zstyle ':fzf-tab:complete:__zoxide_z:*' fzf-preview 'ls --color $realpath'

# =========================
# Shell integrations
# =========================
eval "$(fzf --zsh)"
eval "$(zoxide init --cmd cd zsh)"

# =========================
# uv tooling
# =========================
export VIRTUAL_ENV_DISABLE_PROMPT=1   # activators never change the prompt
eval "$(uv generate-shell-completion zsh)"
eval "$(uvx --generate-shell-completion zsh)"

# =========================
# Tmux Auto-Start
# =========================
if command -v tmux &> /dev/null && [ -z "$TMUX" ]; then
  tmux attach -t default || tmux new -s default
fi

# Use plain vi for git commit messages / amends so a running nvim IDE layout isn't disturbed
export GIT_EDITOR=vi

# =========================
# Pager Configuration
# =========================
export LESS='-R'  # Enable color and arrow key support in less

# =========================
# Paths & Environment Variables
# =========================
if [[ "$IS_MACOS" == "true" ]]; then
    # macOS-specific paths and environment
    export PATH="/usr/local/bin:/opt/homebrew/bin:$PATH"
    export PATH="$PATH:~/.lmstudio/bin"
else
    # Linux-specific paths
    export PATH="/usr/local/bin:$PATH"
fi

export PATH

# =========================
# Platform-specific completions
# =========================
# Terraform completion (only if terraform is installed)
if [[ "$IS_MACOS" == "true" ]]; then
    [[ $commands[terraform] ]] && complete -o nospace -C /opt/homebrew/bin/terraform terraform
else
    [[ $commands[terraform] ]] && complete -o nospace -C terraform terraform
fi

# =========================
# General Aliases
# =========================
# Modern CLI replacements
alias ls='eza --icons --group-directories-first'
alias ll='eza -l --icons --group-directories-first'
alias la='eza -la --icons --group-directories-first'
alias lt='eza --tree --level=2 --icons'
# Use bat as cat only in interactive shells (not Claude Code or scripts), and only if installed
if [[ -o interactive ]] && [[ -z "$CLAUDECODE" ]] && command -v bat >/dev/null 2>&1; then
  alias cat='bat --paging=never'
fi
alias find='fd'

# TUI tool shortcuts
alias lzd='lazydocker'
alias lzg='lazygit'
alias top='btop'
alias sysinfo='fastfetch'
alias speed-test='cloudflare-speed-cli'
alias tux='tuxedo'
alias todo='tuxedo ~/Brain/tasks/todo.txt'

# Other aliases
# vim → single-pane Neovim; bare `nvim` keeps the 3-pane IDE layout; `vi` stays vi
alias vim='nvim --cmd "let g:started_with_layout = 0"'
alias c='clear'
alias k='kubectl'
alias uvr='uv run'
alias p='cd ~/Projects'
alias brain='cd ~/Brain'
eval $(thefuck --alias fak)

# =========================
# macOS-specific Aliases & Functions
# =========================
if [[ "$IS_MACOS" == "true" ]]; then
    # Zscaler management (work-related but macOS-specific)
    alias start-zscaler="open -a /Applications/Zscaler/Zscaler.app --hide; sudo find /Library/LaunchDaemons -name '*zscaler*' -exec launchctl load {} \;"
    alias kill-zscaler="find /Library/LaunchAgents -name '*zscaler*' -exec launchctl unload {} \;;sudo find /Library/LaunchDaemons -name '*zscaler*' -exec launchctl unload {} \;"

    # Brewfile helpers: install a package AND record it to the right Brewfile.
    # Usage: brew-add ripgrep   |   brew-add-work slack --cask   |   brew-add-personal spotify --cask
    DOTFILES_DIR="${DOTFILES_DIR:-$HOME/dotfiles}"
    brew-add()          { brew bundle add "$@" --install --file="$DOTFILES_DIR/Brewfile"; }
    brew-add-work()     { brew bundle add "$@" --install --file="$DOTFILES_DIR/Brewfile.work"; }
    brew-add-personal() { brew bundle add "$@" --install --file="$DOTFILES_DIR/Brewfile.personal"; }
fi

# =========================
# Search Functions
# =========================
# GitHub search function
gh_search() {
    if [ $# -eq 0 ]; then
        echo "Usage: gh_search [-o|--org] <search term>"
        echo "  -o, --org    Search only organization"
        return 1
    fi

    local org_flag=""
    local query=""

    # Check for --org or -o flag
    if [ "$1" = "--org" ] || [ "$1" = "-o" ]; then
        if [[ -z "${GITHUB_ORG:-}" ]]; then
            echo "ghso (org search): GITHUB_ORG is required. Set it via ./scripts/setup.sh, ~/.config/shell/personal.env, or: export GITHUB_ORG=your-org"
            return 1
        fi
        org_flag="org%3A${GITHUB_ORG}+"
        shift
    fi

    query="$*"
    open "https://github.com/search?q=${org_flag}${query// /+}&type=code"
}

# Brave search function
brave() {
    if [ $# -eq 0 ]; then
        echo "Usage: brave <search term>"
        return 1
    fi
    local query="$*"
    open "https://search.brave.com/search?q=${query// /+}"
}

# Search aliases
alias search='brave'
alias s=search
alias ghs='gh_search'        # Search all of GitHub
alias ghso='gh_search --org' # Search only organization
alias ghr='gh browse'
alias ghrb='gh browse -b "$(git branch --show-current)"'
alias ghrp='gh pr view --web'

# =========================
# Machine-Specific Configuration
# =========================
# Source local machine config (not synced - for machine-specific apps, aliases, etc.)
[[ -f ~/.zsh_local_rc ]] && source ~/.zsh_local_rc

# =========================
# Custom Functions
# =========================
# Load custom shell functions
[[ -f ~/.config/shell/functions.zsh ]] && source ~/.config/shell/functions.zsh

# =========================
# Yazy TUI File Manager
# =========================

function y() {
	local tmp="$(mktemp -t "yazi-cwd.XXXXXX")" cwd
	yazi "$@" --cwd-file="$tmp"
	IFS= read -r -d '' cwd < "$tmp"
	[ -n "$cwd" ] && [ "$cwd" != "$PWD" ] && builtin cd -- "$cwd"
	rm -f -- "$tmp"
}

# =========================
# Shell Completions
# =========================
[[ $commands[kubectl] ]] && source <(kubectl completion zsh)
[[ $commands[gh] ]] && source <(gh completion --shell zsh)

# =========================
# Prompt: Starship (load last among prompt setters)
# =========================
export XDG_CONFIG_HOME="$HOME/.config"
export STARSHIP_CONFIG="$XDG_CONFIG_HOME/starship/starship.toml"
eval "$(starship init zsh)"

# =========================
# Transient prompt (auto via zinit) + vicmd_symbol-safe hooks
# =========================
TRANSIENT_PROMPT_TRANSIENT_PROMPT='%(?.%F{green}.%F{red})❯%f '
TRANSIENT_PROMPT_TRANSIENT_RPROMPT=''
zinit light olets/zsh-transient-prompt

# Cursor + prompt redraw to keep Starship's ❮/❯ in sync with keymap
_cursor_by_keymap() {
  case "${KEYMAP:-}" in
    vicmd) printf '\e[2 q' ;;  # steady block
    *)     printf '\e[5 q' ;;  # blinking bar
  esac
}
_zp_keymap_select() { _cursor_by_keymap; zle reset-prompt }
_zp_line_init()     { _cursor_by_keymap; zle reset-prompt }
zle -N zle-keymap-select _zp_keymap_select
zle -N zle-line-init _zp_line_init
_cursor_precmd()    { _cursor_by_keymap }
add-zsh-hook precmd _cursor_precmd

# =========================
# TBD...
# =========================
