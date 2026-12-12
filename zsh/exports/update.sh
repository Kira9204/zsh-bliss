#!/usr/bin/env zsh
nvim-update() {
  nvim --headless "+Lazy! sync" +qa
}

zsh-update() {
  local tool temp_dir

  for tool in "git" "rsync"; do
    if ! command -v "$tool" > /dev/null 2>&1; then
      print -u2 "Cannot update zsh: $tool is not installed."
      return 1
    fi
  done

  (
    temp_dir=$(mktemp -d) || exit $?
    trap 'rm -rf -- "$temp_dir" || exit $?' EXIT

    print "Downloading zsh-bliss..."
    git clone --depth 1 https://github.com/Kira9204/zsh-bliss.git "$temp_dir/repo" || exit $?

    if [[ ! -d "$temp_dir/repo/zsh" ]]; then
      print -u2 "Cannot update zsh: the repository does not contain a zsh directory."
      exit 1
    fi

    print "Updating $HOME/.zsh..."
    rsync -a --exclude='/export_secrets' "$temp_dir/repo/zsh/" "$HOME/.zsh/"
  ) || return $?

  omz-update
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
          print "Updating system..."
          sudo pacman -Syyu
          ;;
        fedora)
          print "Updating user Flatpaks..."
          flatpak update --user -y

          print "Updating system Flatpaks..."
          sudo flatpak update --system -y

          print "Updating system..."
          sudo dnf update --refresh
          ;;
        ubuntu)
          print "Updating snap packages..."
          sudo snap refresh

          print "Updating system packages..."
          sudo apt update && sudo apt full-upgrade
          ;;
        debian)
          print "Updating system..."
          sudo apt update && sudo apt full-upgrade
          ;;
      esac
      ;;
    Darwin)
      if command -v nvim > /dev/null 2>&1; then
        print "Updating homebrew..."
        brew upgrade
      else
        print "Homebrew not installed. Aborting."
      fi
      ;;
  esac

  if command -v nvim > /dev/null 2>&1; then
    print "Updating Neovim plugins..."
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
      print "Updating $name..."
      git -C "$directory" pull --ff-only || return $?
    elif [[ -e "$directory" || -L "$directory" ]]; then
      print -u2 "Cannot install $name: $directory already exists and is not a Git repository."
      return 1
    else
      print "Installing $name..."
      git clone "$repo" "$directory" || return $?
    fi
  done
}
