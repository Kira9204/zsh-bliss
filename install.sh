#!/usr/bin/env bash
# Run with Bash on Linux, macOS, or Windows (Git Bash).
set -u
set -o pipefail

SCRIPT_PATH="${BASH_SOURCE[0]}"
SCRIPT_DIRECTORY=$(dirname -- "$SCRIPT_PATH")
REPO_DIR=$(cd -- "$SCRIPT_DIRECTORY" && pwd -P)
PLATFORM=""
PACKAGE_MANAGER=""
APT_UPDATED=false
ERRORS=0
BACKUP_PATH=""

say() {
  local message="$1"

  printf '%s\n' "$message"
}

die() {
  local message="$1"

  printf 'Error: %s\n' "$message" >&2
  exit 1
}

confirm() {
  local question="$1"
  local answer

  while true; do
    printf '%s [y/N] ' "$question"
    if ! read -r answer; then
      say ''
      die 'Input ended; installation stopped.'
    fi

    case "$answer" in
    [Yy] | [Yy][Ee][Ss])
      return 0
      ;;
    '' | [Nn] | [Nn][Oo])
      return 1
      ;;
    *)
      say 'Please answer yes or no.'
      ;;
    esac
  done
}

choose() {
  local question="$1"
  local default_answer="$2"
  local allowed_answers="$3"
  local answer
  local allowed_answer

  while true; do
    # Questions go to stderr because callers capture the selected answer.
    printf '%s ' "$question" >&2
    if ! read -r answer; then
      die 'Input ended; installation stopped.'
    fi
    if [[ -z "$answer" ]]; then
      answer="$default_answer"
    fi

    for allowed_answer in $allowed_answers; do
      if [[ "$answer" == "$allowed_answer" ]]; then
        printf '%s\n' "$answer"
        return 0
      fi
    done
    say "Choose one of: $allowed_answers" >&2
  done
}

detect_platform() {
  local operating_system
  local ID=""
  local ID_LIKE=""

  operating_system=$(uname -s)
  case "$operating_system" in
  Linux)
    PLATFORM=linux
    # WSL deliberately uses its Linux distribution's packages and paths.
    if [[ -r /etc/os-release ]]; then
      source /etc/os-release
    fi
    case " $ID $ID_LIKE " in
    *' fedora '*)
      PACKAGE_MANAGER=dnf
      ;;
    *' ubuntu '* | *' debian '*)
      PACKAGE_MANAGER=apt-get
      ;;
    *)
      # Other distributions can configure programs that are already installed.
      PACKAGE_MANAGER=""
      ;;
    esac
    ;;
  Darwin)
    PLATFORM=macos
    PACKAGE_MANAGER=brew
    ;;
  MINGW* | MSYS* | CYGWIN*)
    PLATFORM=windows
    PACKAGE_MANAGER=winget.exe
    if ! command -v winget.exe >/dev/null 2>&1 && command -v winget >/dev/null 2>&1; then
      PACKAGE_MANAGER=winget
    fi
    ;;
  *)
    die 'Supported systems: Fedora, Ubuntu, Debian, macOS, and Windows Bash environments.'
    ;;
  esac
}

as_root() {
  local command_to_run=("$@")

  if [[ $EUID -eq 0 ]]; then
    "${command_to_run[@]}"
  elif command -v sudo >/dev/null 2>&1; then
    sudo -- "${command_to_run[@]}"
  else
    say 'sudo is required to install system packages or a global vimrc.' >&2
    return 1
  fi
}

install_package() {
  local program="$1"
  local package="$program"

  if [[ -z "$PACKAGE_MANAGER" ]] || ! command -v "$PACKAGE_MANAGER" >/dev/null 2>&1; then
    say "No supported package manager found for $program. Install it manually and rerun this script." >&2
    if [[ $PLATFORM == macos ]]; then
      say 'Install Homebrew first: https://brew.sh' >&2
    elif [[ $PLATFORM == windows ]]; then
      say 'Install Windows App Installer to get winget.' >&2
    fi
    return 1
  fi

  if [[ "$program" == nvim ]]; then
    package=neovim
  fi

  case "$PACKAGE_MANAGER" in
  apt-get)
    if [[ $APT_UPDATED == false ]]; then
      as_root apt-get update || return 1
      APT_UPDATED=true
    fi
    as_root apt-get install -y "$package"
    ;;
  dnf)
    as_root dnf install -y "$package"
    ;;
  brew)
    brew install "$package"
    ;;
  winget.exe | winget)
    case "$program" in
    vim)
      package=vim.vim
      ;;
    nvim)
      package=Neovim.Neovim
      ;;
    bat)
      package=sharkdp.bat
      ;;
    lsd)
      package=lsd-rs.lsd
      ;;
    *)
      say "This installer has no winget package for $program." >&2
      return 1
      ;;
    esac
    "$PACKAGE_MANAGER" install --id "$package" --exact --source winget
    ;;
  *)
    say "Unsupported package manager: $PACKAGE_MANAGER" >&2
    return 1
    ;;
  esac
}

ensure_program() {
  local program="$1"

  # Windows installation runs in Git Bash, which already includes Git.
  if [[ "$PLATFORM" == windows && "$program" == git ]]; then
    return 0
  fi

  if command -v "$program" >/dev/null 2>&1; then
    say "$program is already installed."
    return 0
  fi
  # Debian and Ubuntu name the bat binary batcat.
  if [[ $program == bat ]] && command -v batcat >/dev/null 2>&1; then
    say 'bat is already installed as batcat.'
    return 0
  fi
  if [[ "$PLATFORM" == windows && "$program" == zsh ]]; then
    say 'Zsh is missing. This installer cannot install Zsh through winget.'
    say 'Use WSL for Zsh, or install Zsh yourself before configuring it here.'
    return 1
  fi

  if ! confirm "$program is missing. Install it using ${PACKAGE_MANAGER:-your package manager}?"; then
    say "Skipping $program."
    return 1
  fi
  if ! install_package "$program"; then
    say "Could not install $program; skipping this component." >&2
    ERRORS=$((ERRORS + 1))
    return 1
  fi
  hash -r
  if [[ "$PLATFORM" == windows ]] && ! command -v "$program" >/dev/null 2>&1; then
    say "$program was installed. Restart your terminal to refresh Windows PATH."
  fi
}

exists() {
  local path="$1"

  [[ -e "$path" || -L "$path" ]]
}

confirm_update() {
  local destination="$1"

  if exists "$destination"; then
    confirm "Update $destination (back up the existing contents first)?"
  else
    return 0
  fi
}

# Move the old entry, including symlinks, to a unique sibling backup.
backup_path() {
  local destination="$1"
  local use_sudo="${2:-false}"
  local backup

  BACKUP_PATH=""
  if ! exists "$destination"; then
    return 0
  fi
  if [[ "$REPO_DIR/" == "$destination/"* ]]; then
    die "Move this checkout outside $destination before replacing that directory."
  fi
  backup="$destination.bak.$(date +%Y%m%d-%H%M%S)"
  while exists "$backup"; do
    backup="$backup.$RANDOM"
  done

  if [[ "$use_sudo" == true ]]; then
    as_root mv -- "$destination" "$backup" || die "Cannot back up $destination"
  else
    mv -- "$destination" "$backup" || die "Cannot back up $destination"
  fi
  BACKUP_PATH=$backup
  say "Backup: $backup"
}

install_file() {
  local source_file="$1"
  local destination="$2"
  local use_sudo="${3:-false}"
  local parent_directory

  if [[ "$source_file" -ef "$destination" ]]; then
    return 0
  fi
  if ! confirm_update "$destination"; then
    return 1
  fi

  backup_path "$destination" "$use_sudo"
  if [[ "$use_sudo" == true ]]; then
    as_root cp -- "$source_file" "$destination" || die "Cannot install $destination"
  else
    parent_directory=$(dirname -- "$destination")
    mkdir -p -- "$parent_directory" || die "Cannot create $parent_directory"
    cp -- "$source_file" "$destination" || die "Cannot install $destination"
  fi
  say "Installed $destination"
}

preserve_local_files() {
  local previous="$1"
  local destination="$2"
  local entry
  local target

  # Include normal files and dotfiles, but exclude . and ..
  for entry in "$previous"/* "$previous"/.[!.]* "$previous"/..?*; do
    if ! exists "$entry"; then
      continue
    fi
    target="$destination/${entry##*/}"
    if ! exists "$target"; then
      cp -RPp -- "$entry" "$destination/" || die "Cannot preserve $entry"
    elif [[ -d "$entry" && -d "$target" && ! -L "$target" ]]; then
      preserve_local_files "$entry" "$target"
    fi
  done
}

install_tree() {
  local source_directory="$1"
  local destination="$2"

  if [[ "$source_directory" -ef "$destination" ]]; then
    return 0
  fi
  if ! confirm_update "$destination"; then
    return 1
  fi

  backup_path "$destination"
  mkdir -p -- "$destination" || die "Cannot create $destination"
  cp -R -- "$source_directory/." "$destination/" || die "Cannot install $destination"
  # Fill gaps after copying: overwriting old symlinks could modify their targets.
  # Keep local-only files (especially .zsh/export_secrets and downloaded plugins).
  if [[ -n "$BACKUP_PATH" && -d "$BACKUP_PATH" ]]; then
    preserve_local_files "$BACKUP_PATH" "$destination"
  fi
  say "Installed $destination"
}

install_zshrc() {
  local destination="$HOME/.zshrc"
  local action="r"

  if exists "$destination"; then
    action=$(choose 'Existing .zshrc: [a]ppend, [r]eplace, or [s]kip? [s]' s 'a r s')
    if [[ -z "$action" ]]; then
      exit 1
    fi
  fi
  case "$action" in
  s)
    return 0
    ;;
  a)
    if [[ ! -f "$destination" ]]; then
      say 'Cannot append to a non-file .zshrc.' >&2
      return 1
    fi
    if grep -Fxq \
      -e 'source "$HOME/.zsh/init.sh"' \
      -e 'source $HOME/.zsh/init.sh' \
      -e 'source ~/.zsh/init.sh' \
      -e '. "$HOME/.zsh/init.sh"' \
      -e '. $HOME/.zsh/init.sh' \
      -e '. ~/.zsh/init.sh' "$destination"; then
      say '.zshrc already sources .zsh/init.sh.'
      return 0
    fi
    backup_path "$destination"
    cp -- "$BACKUP_PATH" "$destination" || die 'Cannot preserve .zshrc'
    printf '\n# zsh-bliss\nsource "$HOME/.zsh/init.sh"\n' >>"$destination" || die 'Cannot append to .zshrc'
    ;;
  r)
    backup_path "$destination"
    cp -- "$REPO_DIR/zshrc" "$destination" || die 'Cannot install .zshrc'
    ;;
  *)
    die "Unexpected .zshrc action: $action"
    ;;
  esac
  say "Installed $destination"
}

clone_dependency() {
  local repository_url="$1"
  local destination="$2"

  if [[ -d "$destination" ]]; then
    say "Keeping existing $destination"
    return 0
  fi
  if exists "$destination"; then
    say "Cannot clone into $destination: a file or broken symlink already exists." >&2
    ERRORS=$((ERRORS + 1))
    return 1
  fi
  if ! git clone --depth 1 "$repository_url" "$destination"; then
    ERRORS=$((ERRORS + 1))
    return 1
  fi
}

install_zsh() {
  local plugin_directory="$HOME/.zsh/oh-my-zsh/custom/plugins"

  if ! confirm 'Install the Zsh configuration?'; then
    return 0
  fi
  if ! ensure_program zsh; then
    return 0
  fi
  if ! install_tree "$REPO_DIR/zsh" "$HOME/.zsh"; then
    return 0
  fi

  if confirm 'Install missing Oh My Zsh, autosuggestions, and syntax highlighting dependencies?'; then
    if ensure_program git; then
      clone_dependency https://github.com/ohmyzsh/ohmyzsh.git "$HOME/.oh-my-zsh"
      clone_dependency https://github.com/zsh-users/zsh-autosuggestions.git "$plugin_directory/zsh-autosuggestions"
      clone_dependency https://github.com/zsh-users/zsh-syntax-highlighting.git "$plugin_directory/zsh-syntax-highlighting"
    fi
  fi
  install_zshrc
  say 'Start zsh to load the configuration. The login shell is not changed.'
}

install_global_vimrc() {
  local system_vimrc="/etc/vim/vimrc"
  local source_line="source /etc/vimrc"

  if ! install_file "$REPO_DIR/vimrc" /etc/vimrc true; then
    return 0
  fi
  if [[ "$PACKAGE_MANAGER" != apt-get ]]; then
    return 0
  fi

  # Debian and Ubuntu load /etc/vim/vimrc rather than /etc/vimrc.
  if grep -Fxq "$source_line" "$system_vimrc" 2>/dev/null; then
    return 0
  fi
  if ! confirm "Add a source line in $system_vimrc to load /etc/vimrc?"; then
    return 0
  fi

  backup_path "$system_vimrc" true
  if [[ -n "$BACKUP_PATH" ]]; then
    as_root cp -- "$BACKUP_PATH" "$system_vimrc" || die "Cannot preserve $system_vimrc"
  fi
  printf '\n%s\n' "$source_line" | as_root tee -a "$system_vimrc" >/dev/null || die 'Cannot activate global vimrc'
}

install_vim() {
  local destination="$HOME/.vimrc"
  local location
  local vim_version
  local LC_ALL="C"

  export LC_ALL
  if ! confirm 'Install the Vim configuration?'; then
    return 0
  fi
  if ! ensure_program vim; then
    return 0
  fi

  if [[ $PLATFORM == windows ]]; then
    # Native Vim uses _vimrc; the Vim bundled with MSYS2/Git Bash uses .vimrc.
    destination="$HOME/_vimrc"
    if command -v vim >/dev/null 2>&1; then
      vim_version=$(vim --version)
      if grep -Eq 'user vimrc file:.*[/\\]\.vimrc"' <<<"$vim_version"; then
        destination="$HOME/.vimrc"
      fi
    fi
  elif [[ $PLATFORM == linux ]]; then
    location=$(choose 'Vim configuration: [h]ome (~/.vimrc), [g]lobal (/etc/vimrc), or [s]kip? [h]' h 'h g s')
    case "$location" in
    h)
      destination="$HOME/.vimrc"
      ;;
    s)
      return 0
      ;;
    g)
      install_global_vimrc
      return 0
      ;;
    '')
      exit 1
      ;;
    *)
      die "Unexpected Vim configuration choice: $location"
      ;;
    esac
  fi
  install_file "$REPO_DIR/vimrc" "$destination" || return 0
}

windows_path() {
  local path="$1"

  if command -v cygpath >/dev/null 2>&1; then
    cygpath -u "$path"
  else
    printf '%s\n' "$path"
  fi
}

lua_string() {
  local value="$1"

  # Quote a path for the Lua loader, including spaces, quotes, and backslashes.
  value=${value//\\/\\\\}
  value=${value//\'/\\\'}
  value=${value//$'\n'/\\n}
  value=${value//$'\r'/\\r}
  printf "'%s'" "$value"
}

install_nvim() {
  local destination="$HOME/conf/nvim"
  local needs_loader=true
  local config_home
  local config_directory
  local config_path
  local quoted_config_path

  if ! confirm 'Install the Neovim configuration in ~/conf/nvim?'; then
    return 0
  fi
  if ! ensure_program nvim; then
    return 0
  fi
  if ! ensure_program git; then
    return 0
  fi

  if [[ $PLATFORM == windows ]]; then
    config_home="${LOCALAPPDATA:-$HOME/AppData/Local}"
    config_home="${XDG_CONFIG_HOME:-$config_home}"
    config_home=$(windows_path "$config_home")
    config_path=$(cygpath -m "$destination")
    if [[ -z "$config_path" ]]; then
      die 'cygpath is required in Windows Bash environments.'
    fi
  else
    config_home="${XDG_CONFIG_HOME:-$HOME/.config}"
    config_path="$destination"
  fi
  config_directory="$config_home/${NVIM_APPNAME:-nvim}"

  # An existing link or XDG_CONFIG_HOME may already point at the requested tree.
  if [[ "$destination" == "$config_directory" ]]; then
    needs_loader=false
  elif [[ ! -L "$destination" && "$destination" -ef "$config_directory" ]]; then
    needs_loader=false
  elif ! confirm_update "$config_directory"; then
    return 0
  fi
  if ! install_tree "$REPO_DIR/nvim" "$destination"; then
    return 0
  fi

  # Neovim rejects a configuration directory containing both startup formats.
  backup_path "$destination/init.vim"
  if [[ "$needs_loader" == false ]]; then
    return 0
  fi

  backup_path "$config_directory"
  mkdir -p -- "$config_directory" || die "Cannot create $config_directory"
  quoted_config_path=$(lua_string "$config_path")

  # A loader avoids Windows symlink privileges while keeping the files in ~/conf.
  cat >"$config_directory/init.lua" <<EOF || die 'Cannot write the Neovim loader'
-- zsh-bliss: configuration lives in ~/conf/nvim.
local config = $quoted_config_path
vim.opt.rtp:prepend(config)
vim.opt.rtp:append(config .. "/after")
dofile(config .. "/init.lua")
EOF

  say "Installed Neovim loader in $config_directory/init.lua"
  say 'Neovim downloads its plugins on first launch (requires network access).'
}

register_windows_font() {
  local font_file="$1"
  local font_name
  local windows_font_path
  local registry_key='HKCU\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Fonts'
  local MSYS2_ARG_CONV_EXCL='*'

  # Prevent Git Bash/MSYS2 from treating reg.exe's /v, /t, and /d as paths.
  export MSYS2_ARG_CONV_EXCL
  font_name=$(basename -- "$font_file")
  windows_font_path=$(cygpath -w "$font_file")
  if [[ -z "$windows_font_path" ]]; then
    die 'cygpath is required to register Windows fonts.'
  fi

  reg.exe add "$registry_key" \
    /v "$font_name (TrueType)" \
    /t REG_SZ \
    /d "$windows_font_path" \
    /f || die "Cannot register $font_file"
}

install_fonts() {
  local directory
  local font_file
  local font_name
  local destination

  if ! confirm 'Install the bundled JetBrains Mono Nerd Fonts for this user?'; then
    return 0
  fi
  case "$PLATFORM" in
  linux)
    directory="${XDG_DATA_HOME:-$HOME/.local/share}/fonts"
    ;;
  macos)
    directory="$HOME/Library/Fonts"
    ;;
  windows)
    directory="${LOCALAPPDATA:-$HOME/AppData/Local}"
    directory=$(windows_path "$directory")
    directory="$directory/Microsoft/Windows/Fonts"
    ;;
  *)
    die "Unsupported font installation platform: $PLATFORM"
    ;;
  esac

  mkdir -p -- "$directory" || die "Cannot create $directory"
  for font_file in "$REPO_DIR"/fonts/*.ttf; do
    font_name=$(basename -- "$font_file")
    destination="$directory/$font_name"
    if ! install_file "$font_file" "$destination"; then
      continue
    fi
    if [[ $PLATFORM == windows ]]; then
      register_windows_font "$destination"
    fi
  done
  if [[ $PLATFORM == linux ]] && command -v fc-cache >/dev/null 2>&1; then
    fc-cache -f "$directory" || die 'Cannot refresh the font cache'
  fi
  say 'Select JetBrainsMono Nerd Font in your terminal settings. Restart apps (or sign out on Windows) to refresh fonts.'
}

install_gitconfig() {
  local name
  local email

  if ! confirm 'Install the Git configuration (preserve your current name and email)?'; then
    return 0
  fi
  if ! ensure_program git; then
    return 0
  fi
  name=$(git config --global user.name 2>/dev/null || true)
  email=$(git config --global user.email 2>/dev/null || true)
  if ! install_file "$REPO_DIR/gitconfig" "$HOME/.gitconfig"; then
    return 0
  fi

  # Never install the template's placeholder identity.
  git config --file "$HOME/.gitconfig" --unset-all user.name || die 'Cannot remove the template Git name'
  git config --file "$HOME/.gitconfig" --unset-all user.email || die 'Cannot remove the template Git email'
  if [[ -n "$name" ]]; then
    git config --file "$HOME/.gitconfig" user.name "$name" || die 'Cannot restore Git name'
  fi
  if [[ -n "$email" ]]; then
    git config --file "$HOME/.gitconfig" user.email "$email" || die 'Cannot restore Git email'
  fi
}

main() {
  local argument_count="$#"

  if [[ "$argument_count" -ne 0 ]]; then
    die 'Usage: bash install.sh (interactive; run as your normal user)'
  fi
  if [[ -z "${HOME:-}" || ! -d "$HOME" ]]; then
    die 'HOME must point to an existing user directory.'
  fi
  if [[ -z "$REPO_DIR" ]]; then
    die 'Cannot find the directory containing install.sh.'
  fi

  detect_platform
  say "zsh-bliss installer ($PLATFORM; packages: ${PACKAGE_MANAGER:-manual installation})"
  say "Installing for $HOME. Each component is optional; existing files are backed up."
  say 'Run as your normal user; sudo is used only for packages and global Vim files.'

  install_fonts
  install_zsh
  install_vim
  install_nvim
  install_gitconfig
  if confirm 'Check/install lsd (optional ls replacement)?'; then
    ensure_program lsd
  fi
  if confirm 'Check/install bat (optional cat replacement)?'; then
    ensure_program bat
  fi
  if [[ $ERRORS -gt 0 ]]; then
    say "Installation finished with $ERRORS failed dependency installation(s). See the messages above." >&2
    return 1
  fi
  say 'Installation finished.'
}

if [[ "$SCRIPT_PATH" == "$0" ]]; then
  main "$@"
fi
