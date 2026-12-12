# zsh-bliss

Linux+Mac+Windows custom configurations and themes i use on my work and private machines.  
Lots of useful aliases for developers are included!  
Includes configuration for tools like VIM and Neovim too.

## Installation

From a checkout of this repository, run:

```sh
bash install.sh
```

Run as your normal user. The installer asks about every component, checks for
existing programs, and offers to install missing ones. Answering no skips that
component. It uses `sudo` only for system packages and global Vim configuration.
Existing files are backed up beside the originals with a `.bak.<timestamp>` suffix
before changes; directory updates retain local-only files, including Zsh secrets
and downloaded plugins. You can also decline each existing configuration update.

| Component   | Destination                                                                                                                                                    |
| ----------- | -------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| Fonts       | Linux: `${XDG_DATA_HOME:-~/.local/share}/fonts`; macOS: `~/Library/Fonts`; Windows: `%LOCALAPPDATA%/Microsoft/Windows/Fonts` (registered for the current user) |
| Zsh         | `~/.zsh`                                                                                                                                                       |
| Zsh startup | `~/.zshrc`: choose append, replace, or skip; sources `"$HOME/.zsh/init.sh"`                                                                                    |
| Neovim      | `~/conf/nvim`; a small `init.lua` loader in Neovim's normal configuration directory loads these files                                                          |
| Vim         | `~/.vimrc`, or choose `/etc/vimrc` on Linux; native Windows uses `~/_vimrc`                                                                                    |
| Git         | `~/.gitconfig`; preserves your current Git name/email and removes template placeholders                                                                        |

The Neovim loader respects `XDG_CONFIG_HOME` and `NVIM_APPNAME`, and uses
`%LOCALAPPDATA%/nvim` on native Windows by default, following
[Neovim's configuration paths](https://neovim.io/doc/user/starting/#standard-path).
Neovim needs Git and network access to download its plugins on first launch.
Distribution packages may provide older Neovim versions than the bundled plugins
support; upgrade Neovim if a plugin reports a version requirement.

For Zsh, the installer also offers to clone Oh My Zsh, `zsh-autosuggestions`, and
`zsh-syntax-highlighting`, retaining existing installations. It offers `lsd` and
`bat` separately as optional tools. The login shell is left as configured. Select
JetBrainsMono Nerd Font in your terminal after installing the fonts.

Supported package managers are `dnf` on Fedora, `apt-get` on Ubuntu/Debian, and
Homebrew on macOS. Install [Homebrew](https://brew.sh) first if you need missing
macOS programs. For global Vim configuration, Ubuntu/Debian users are also offered
a source line in `/etc/vim/vimrc`, the file their Vim packages normally load.
An existing personal Vim configuration can override global settings.

On Windows, run from Git Bash (not PowerShell directly). Git is assumed to be
available from Git Bash; other missing native programs are installed with
`winget`. Install Windows App Installer first
if `winget` is missing. Existing Zsh installations can be configured, but this
installer cannot install Zsh through winget; if Zsh is missing, it skips that
component. You can also run the script inside WSL, which uses Linux packages and
paths. Restart your terminal after a winget installation to refresh PATH, and
sign out if newly installed Windows fonts are not visible. The repository's
`windows/` directory is skipped.

## Updating

Run `zsh-update` to download the latest configuration from this repository and
copy its `zsh/` contents into `~/.zsh`. This requires `git` and `rsync`.
Matching files are overwritten, but `~/.zsh/export_secrets` is left untouched
and local-only files are retained. Other configuration files, such as `~/.zshrc`
and Neovim settings, are not updated.

After a successful copy, `zsh-update` runs `omz-update` to install or update
Oh My Zsh and its plugins. Start a new shell to load the updated configuration.

## Screenshots

### Command autocomplete

![Command autocomplete with a suggestion from shell history](screenshots/autocomplete.png)

### File and directory completion

![Tab completion showing available files and directories](screenshots/autocomplete-file.png)

### Directory listing

![Directory listing with file and folder icons](screenshots/ls.png)

### Java project

Uses `if [[ -f pom.xml || -f build.gradle || -f build.gradle.kts || -f gradle.properties || -f settings.gradle || $has_jar_files == true ]]; then` on the top level only

![Shell prompt in a Java project](screenshots/java.png)

### Node.js project

Uses `if [[ -f package.json || $has_js_ts_files == true ]]; then` on the top level only

![Shell prompt in a Node.js project](screenshots/nodejs.png)

### Rust project

Rust projects show `RUST <version>` from `rustc --version` when the current directory contains
`Cargo.toml`, `Cargo.lock`, `rust-toolchain.toml`, `rust-toolchain`, or a `*.rs` file.
Requires `rustc` to be available and working. Detection checks the top level only.

![Shell prompt showing the Rust version in a Rust project](screenshots/rust.png)

### Go project

Go projects show `GO <version>` from `go version` when the current directory contains
`go.mod`, `go.work`, `go.sum`, or a `*.go` file.
Requires `go` to be available and working. Detection checks the top level only.

![Shell prompt showing the Go version in a Go project](screenshots/go.png)

### Non-zero exit status

![Shell prompt after a command exits with a non-zero status](screenshots/non-0-exit.png)

### Command timer

![Shell prompt showing the elapsed time for a command](screenshots/timer.png)
