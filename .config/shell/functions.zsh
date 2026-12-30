# =========================
# Omarchy-Style Shell Functions
# =========================

# Compression & Extraction
# =========================

# Compress a directory into a tar.gz archive
compress() {
  if [ $# -eq 0 ]; then
    echo "Usage: compress <directory>"
    return 1
  fi
  tar -czf "${1%/}.tar.gz" "$1"
  echo "Compressed $1 to ${1%/}.tar.gz"
}

# Extract various archive formats
extract() {
  if [ $# -eq 0 ]; then
    echo "Usage: extract <archive>"
    return 1
  fi
  
  if [ ! -f "$1" ]; then
    echo "Error: File not found: $1"
    return 1
  fi
  
  case "$1" in
    *.tar.gz|*.tgz)
      tar -xzf "$1"
      echo "Extracted $1"
      ;;
    *.tar.bz2|*.tbz2)
      tar -xjf "$1"
      echo "Extracted $1"
      ;;
    *.tar)
      tar -xf "$1"
      echo "Extracted $1"
      ;;
    *.zip)
      unzip "$1"
      echo "Extracted $1"
      ;;
    *.gz)
      gunzip "$1"
      echo "Extracted $1"
      ;;
    *.bz2)
      bunzip2 "$1"
      echo "Extracted $1"
      ;;
    *.rar)
      unrar x "$1"
      echo "Extracted $1"
      ;;
    *.7z)
      7z x "$1"
      echo "Extracted $1"
      ;;
    *)
      echo "Error: Unknown archive format: $1"
      echo "Supported formats: .tar.gz, .tar.bz2, .tar, .zip, .gz, .bz2, .rar, .7z"
      return 1
      ;;
  esac
}

# Image Conversion Functions
# =========================

# Convert images to JPG format
img2jpg() {
  if [ $# -eq 0 ]; then
    echo "Usage: img2jpg <image1> [image2] [image3] ..."
    echo "Converts images to JPG format using ImageMagick"
    return 1
  fi
  
  for img in "$@"; do
    if [ ! -f "$img" ]; then
      echo "Warning: File not found, skipping: $img"
      continue
    fi
    
    local output="${img%.*}.jpg"
    convert "$img" "$output"
    echo "Converted: $img → $output"
  done
}

# Convert images to PNG format
img2png() {
  if [ $# -eq 0 ]; then
    echo "Usage: img2png <image1> [image2] [image3] ..."
    echo "Converts images to PNG format using ImageMagick"
    return 1
  fi
  
  for img in "$@"; do
    if [ ! -f "$img" ]; then
      echo "Warning: File not found, skipping: $img"
      continue
    fi
    
    local output="${img%.*}.png"
    convert "$img" "$output"
    echo "Converted: $img → $output"
  done
}

# Convert images to WebP format (modern, efficient)
img2webp() {
  if [ $# -eq 0 ]; then
    echo "Usage: img2webp <image1> [image2] [image3] ..."
    echo "Converts images to WebP format using ImageMagick"
    return 1
  fi
  
  for img in "$@"; do
    if [ ! -f "$img" ]; then
      echo "Warning: File not found, skipping: $img"
      continue
    fi
    
    local output="${img%.*}.webp"
    convert "$img" "$output"
    echo "Converted: $img → $output"
  done
}

# Resize image to specific width (maintains aspect ratio)
imgresize() {
  if [ $# -lt 2 ]; then
    echo "Usage: imgresize <width> <image1> [image2] [image3] ..."
    echo "Example: imgresize 1920 photo.jpg"
    return 1
  fi
  
  local width="$1"
  shift
  
  for img in "$@"; do
    if [ ! -f "$img" ]; then
      echo "Warning: File not found, skipping: $img"
      continue
    fi
    
    local output="${img%.*}_${width}w.${img##*.}"
    convert "$img" -resize "${width}x" "$output"
    echo "Resized: $img → $output (width: ${width}px)"
  done
}

# Metadata Management
# =========================

# Scrub metadata from images and PDFs
scrub_metadata() {
  if [ $# -eq 0 ]; then
    echo "Usage: scrub_metadata <file1> [file2] [file3] ..."
    echo "Removes EXIF and metadata from images and PDFs"
    echo "Supported formats: jpg, jpeg, png, pdf"
    return 1
  fi
  
  for file in "$@"; do
    if [ ! -f "$file" ]; then
      echo "Warning: File not found, skipping: $file"
      continue
    fi
    
    case "$file" in
      *.jpg|*.jpeg|*.png)
        exiftool -all= -overwrite_original "$file"
        echo "✓ Metadata scrubbed: $file"
        ;;
      *.pdf)
        exiftool -all:all= -overwrite_original "$file"
        echo "✓ Metadata scrubbed: $file"
        ;;
      *)
        echo "✗ Unsupported file type: $file"
        echo "  Supported: .jpg, .jpeg, .png, .pdf"
        ;;
    esac
  done
}

# View metadata from images and PDFs
view_metadata() {
  if [ $# -eq 0 ]; then
    echo "Usage: view_metadata <file>"
    echo "Displays EXIF and metadata from images and PDFs"
    return 1
  fi
  
  exiftool "$1"
}

# Utility Functions
# =========================

# Create a directory and cd into it
mkcd() {
  if [ $# -eq 0 ]; then
    echo "Usage: mkcd <directory>"
    return 1
  fi
  mkdir -p "$1" && cd "$1"
}

# Quick backup of a file (creates file.bak)
backup() {
  if [ $# -eq 0 ]; then
    echo "Usage: backup <file>"
    return 1
  fi
  cp "$1" "$1.bak"
  echo "Backed up: $1 → $1.bak"
}

# Weather city shortcuts: key → location passed to rustormy -c
typeset -gA WEATHER_CITIES=(
  charlotte-nc     "Charlotte, NC"
  chicago          "Chicago, IL"
  columbus-oh      "Columbus, OH"
  dallas           "Dallas, TX"
  new-york         "New York, NY"
  philly           "Philadelphia, PA"
  san-francisco    "San Francisco, CA"
  wilmington-de    "Wilmington, DE"
)

# Resolve arguments to a location string. Takes a table key (tab-completes) or
# a free-form city, with an optional two-letter state at the end
# (e.g. `weather Wilmington de`). Prints "City, ST" or the free-form name.
_weather_location() {
  if (( $# == 0 )); then
    print -r -- "Chicago, IL"
    return
  fi
  local key="${(L)*}"
  key="${key// /-}"
  if (( ${+WEATHER_CITIES[$key]} )); then
    print -r -- "${WEATHER_CITIES[$key]}"
    return
  fi
  local -a words=("$@")
  local last="${words[-1]}"
  if (( $# >= 2 && ${#last} == 2 )); then
    print -r -- "${(j: :)words[1,-2]}, ${(U)last}"
  else
    print -r -- "${(j: :)words}"
  fi
}

# Current conditions from rustormy
weather() {
  rustormy -c "$(_weather_location "$@")" --name --colors -u imperial
}

# Multi-day forecast from wttr.in (wttr.in wants "City,ST" with no spaces)
forecast() {
  local loc="$(_weather_location "$@")"
  loc="${loc/, /,}"
  loc="${loc// /+}"
  curl "wttr.in/${loc}?u"
}

_weather_cities() {
  compadd -- ${(k)WEATHER_CITIES}
}
compdef _weather_cities weather forecast

# Generate a random password
genpass() {
  local length="${1:-16}"
  LC_ALL=C tr -dc 'A-Za-z0-9!@#$%^&*' < /dev/urandom | head -c "$length"
  echo
}

# Quick HTTP server in current directory
serve() {
  local port="${1:-8000}"
  echo "Starting HTTP server on port $port..."
  python3 -m http.server "$port"
}

# Git Helpers
# =========================

# Switch to the remote's default branch. Replaces the oh-my-zsh gcd alias, which
# guesses a branch name. Needs origin/HEAD; if it is missing, run
# `git remote set-head origin --auto` once in the repo.
unalias gcd 2>/dev/null
gcd() {
  local ref
  ref=$(git symbolic-ref --quiet --short refs/remotes/origin/HEAD) || {
    echo "fatal: origin/HEAD is not set. Run 'git remote set-head origin --auto'." >&2
    return 1
  }
  git switch "${ref#origin/}"
}

# Tmux Helpers
# =========================

# Quick IDE layout: splits current pane into 3-pane layout (nvim + shell + claude)
# Usage: tmux_ide [path]  (default: current dir)
tmux_ide() {
  local path="${1:-.}"
  # Right split: Claude/shell (vertical)
  tmux split-window -h -c "$path"
  # Bottom split: Shell under main (horizontal)
  tmux select-pane -L
  tmux split-window -v -c "$path" -s 15
  # Focus back to main pane
  tmux select-pane -U
}

# Launch nvim in 3-pane tmux layout
nvim_ide() {
  tmux_ide "$(pwd)"
  tmux select-pane -L
  nvim "$@"
}

# macOS: caffeinate wrappers (requires IS_MACOS, see setup / personal.env)
# =========================
if [[ "$IS_MACOS" == "true" ]]; then
  caff() {
    caffeinate -d -i "$@"
  }

  _caff() {
    (( CURRENT > 1 )) || return
    words=(${words[@]:1})
    (( CURRENT-- ))
    _normal
  }
  compdef _caff caff

  # Attach idle/display wake assertion to the newest process matching a pattern
  caffp() {
    if [[ $# -lt 1 ]]; then
      echo "Usage: caffp <pgrep pattern>"
      return 1
    fi
    local pid
    pid=$(pgrep -n -f "$1") || return 1
    caffeinate -d -i -w "$pid"
  }
fi

