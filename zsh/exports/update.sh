#!/usr/bin/env zsh
nvim-update() {
  nvim --headless "+Lazy! sync" +qa
}

system-update() {
  case "$(uname -s)" in
    Linux)
      local ID=""
      if [[ -r /etc/os-release ]]; then
        ID=$(
          . /etc/os-release
          # Arch derivatives identify their base distribution in ID_LIKE.
          if [[ " ${ID_LIKE:-} " == *" arch "* ]]; then
            printf '%s' arch
          else
            printf '%s' "$ID"
          fi
        )
      fi

      case "$ID" in
        arch)
          echo "Updating system..."
          sudo pacman -Syyu
          ;;
        fedora)
          echo "Updating user Flatpaks..."
          flatpak update --user -y

          echo "Updating system Flatpaks..."
          sudo flatpak update --system -y

          echo "Updating system..."
          sudo dnf update --refresh
          ;;
        ubuntu)
          echo "Updating snap packages..."
          sudo snap refresh

          echo "Updating system packages..."
          sudo apt update && sudo apt full-upgrade
          ;;
        debian)
          echo "Updating system..."
          sudo apt update && sudo apt full-upgrade
          ;;
      esac
      ;;
    Darwin)
      if command -v nvim > /dev/null 2>&1; then
        echo "Updating homebrew..."
        brew upgrade
      else
        echo "Homebrew not installed. Aborting."
      fi
      ;;
  esac

  if command -v nvim > /dev/null 2>&1; then
    echo "Updating Neovim plugins..."
    nvim-update
  fi

  omz-update
}

omz-install() {
  omz-update
}
# Installs missing repositories and updates existing ones without resetting local changes.
omz-update() {
  local omz_dir="$HOME/.oh-my-zsh"
  local custom_dir="${ZSH_CUSTOM:-$omz_dir/custom}"
  local name repo directory

  for name in "oh-my-zsh" "zsh-syntax-highlighting" "zsh-autosuggestions"; do
    if [[ "$name" == "oh-my-zsh" ]]; then
      repo="https://github.com/ohmyzsh/ohmyzsh.git"
      directory="$omz_dir"
    else
      repo="https://github.com/zsh-users/$name.git"
      directory="$custom_dir/plugins/$name"
    fi

    if [[ -e "$directory/.git" ]]; then
      echo "Updating $name..."
      git -C "$directory" pull --ff-only || return $?
    elif [[ -e "$directory" || -L "$directory" ]]; then
      echo "Cannot install $name: $directory already exists and is not a Git repository." >&2
      return 1
    else
      echo "Installing $name..."
      git clone "$repo" "$directory" || return $?
    fi
  done
}
