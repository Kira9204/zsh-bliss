#!/usr/bin/env zsh
local has_missing_deps=false
if [[ ! -d "$HOME/.oh-my-zsh" ]]; then
  print -u2 "oh-my-zsh is missing. Run omz-install to install it."
  has_missing_deps=true
fi

if [[ ! -d "$HOME/.zsh/oh-my-zsh/custom/plugins/zsh-syntax-highlighting" ]]; then
  print -u2 "zsh-syntax-highlighting is missing. Run omz-install to install it."
  has_missing_deps=true
fi

if [[ ! -d "$HOME/.zsh/oh-my-zsh/custom/plugins/zsh-autosuggestions" ]]; then
  print -u2 "zsh-autosuggestions is missing. Run omz-install to install it."
  has_missing_deps=true
fi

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

if [[ "$has_missing_deps" == true ]]; then
  print -u2 "One or more dependencies are missing. Please run omz-install to install them."
  return 1
fi
