#!/usr/bin/env bash
PLUGIN_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

get_tmux_option() {
  local option value default
  option="$1"
  default="$2"
  value="$(tmux show-option -gqv "$option")"

  if [ -n "$value" ]; then
    echo "$value"
  else
    echo "$default"
  fi
}

detect_system_appearance() {
  # Detect macOS system appearance (Dark/Light)
  # Returns "dark" or "light"
  local appearance
  appearance=$(defaults read -g AppleInterfaceStyle 2>/dev/null || echo "Light")
  if [[ "$appearance" == "Dark" ]]; then
    echo "dark"
  else
    echo "light"
  fi
}

set() {
  local option=$1
  local value=$2
  tmux_commands+=(set-option -gq "$option" "$value" ";")
}

setw() {
  local option=$1
  local value=$2
  tmux_commands+=(set-window-option -gq "$option" "$value" ";")
}

main() {
  local variant_option
  variant_option="$(get_tmux_option "@cyberdream_variant" "")"

  local theme
  if [[ "$variant_option" == "auto" ]] || [[ -z "$variant_option" ]]; then
    theme="$(detect_system_appearance)"
  else
    theme="$variant_option"
  fi

  # Aggregate all commands in one array
  local tmux_commands=()

  # Load the selected theme colors from file
  local theme_file="${PLUGIN_DIR}/cyberdream-${theme}.tmuxtheme"
  while IFS='=' read -r key value; do
    [[ "$key" =~ ^#.*$ ]] && continue
    [[ -z "$key" ]] && continue
    eval "local $key=$value"
  done < "$theme_file"

  # status
  set status "on"
  set status-bg "${thm_bg}"
  set status-justify "left"
  set status-left-length "100"
  set status-right-length "100"

  # messages
  set message-style "fg=${thm_cyan},bg=${thm_gray},align=centre"
  set message-command-style "fg=${thm_cyan},bg=${thm_gray},align=centre"

  # panes
  set pane-border-style "fg=${thm_gray_dim}"
  set pane-active-border-style "fg=${thm_blue}"

  # windows
  setw window-status-activity-style "fg=${thm_fg},bg=${thm_bg},none"
  setw window-status-separator ""
  setw window-status-style "fg=${thm_fg},bg=${thm_bg},none"

  # --------=== Statusline

  local right_separator
  right_separator="$(get_tmux_option "@cyberdream_right_separator" "")"
  readonly right_separator

  local left_separator
  left_separator="$(get_tmux_option "@cyberdream_left_separator" "")"
  readonly left_separator

  # Status line components
  local show_pane
  readonly show_pane="#[fg=${thm_blue},bg=${thm_gray}]${right_separator}#[fg=${thm_bg},bg=${thm_blue}] 󰳋 #[fg=${thm_fg},bg=${thm_gray}] #{pane_index}/#{window_panes} "

  local show_window
  readonly show_window="#[fg=${thm_purple},bg=${thm_bg},nobold,nounderscore,noitalics]${right_separator}#[fg=${thm_bg},bg=${thm_purple},nobold,nounderscore,noitalics] #[fg=${thm_fg},bg=${thm_gray}] #W "

  local show_session
  readonly show_session="#[fg=${thm_green}]#[bg=${thm_gray}]${right_separator}#[bg=${thm_green}]#[fg=${thm_bg}] #[fg=${thm_fg},bg=${thm_gray}] #S "

  set status-left ""
  set status-right "${show_pane}${show_window}${show_session}"

  local show_window_status
  readonly show_window_status="#[fg=${thm_fg},bg=${thm_bg}] #W "

  local show_window_status_current
  readonly show_window_status_current="#[fg=${thm_bg},bg=${thm_blue}] #W #[fg=${thm_blue},bg=${thm_bg}]${left_separator}#[fg=${thm_fg},bg=${thm_bg},nobold,nounderscore,noitalics] "

  setw window-status-format "${show_window_status}"
  setw window-status-current-format "${show_window_status_current}"

  # --------=== Modes
  setw clock-mode-colour "${thm_blue}"
  setw mode-style "fg=${thm_pink} bg=${thm_gray} bold"

  tmux "${tmux_commands[@]}"
}

main "$@"
