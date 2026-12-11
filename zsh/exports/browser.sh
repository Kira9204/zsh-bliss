# Looks for Brave Origin, Brave, then Google Chrome (in PATH and standard install locations).
_browser_find() {
  local os="$1" browser="" candidate
  local -a candidates

  case "$os" in
    Darwin)
      candidates=(
        "/Applications/Brave Origin.app/Contents/MacOS/Brave Origin"
        "$HOME/Applications/Brave Origin.app/Contents/MacOS/Brave Origin"
        "/Applications/Brave Browser.app/Contents/MacOS/Brave Browser"
        "$HOME/Applications/Brave Browser.app/Contents/MacOS/Brave Browser"
        "/Applications/Google Chrome.app/Contents/MacOS/Google Chrome"
        "$HOME/Applications/Google Chrome.app/Contents/MacOS/Google Chrome"
      )
      ;;
    Linux)
      candidates=(
        brave-origin brave-origin-browser
        /opt/brave.com/brave-origin/brave
        brave-browser brave
        /opt/brave.com/brave/brave
        /snap/bin/brave
        /var/lib/flatpak/exports/bin/com.brave.Browser
        "$HOME/.local/share/flatpak/exports/bin/com.brave.Browser"
        google-chrome google-chrome-stable
        /opt/google/chrome/google-chrome
        /var/lib/flatpak/exports/bin/com.google.Chrome
        "$HOME/.local/share/flatpak/exports/bin/com.google.Chrome"
      )
      ;;
    MINGW* | MSYS* | CYGWIN*)
      local pf pf86 lad
      pf="$(cygpath -u "${PROGRAMFILES:-C:\\Program Files}")"
      pf86="$(cygpath -u "C:\\Program Files (x86)")"
      lad="$(cygpath -u "${LOCALAPPDATA:-$USERPROFILE\\AppData\\Local}")"
      candidates=(
        "$pf/BraveSoftware/Brave-Origin/Application/brave.exe"
        "$pf86/BraveSoftware/Brave-Origin/Application/brave.exe"
        "$lad/BraveSoftware/Brave-Origin/Application/brave.exe"
        "$pf/BraveSoftware/Brave-Browser/Application/brave.exe"
        "$pf86/BraveSoftware/Brave-Browser/Application/brave.exe"
        "$lad/BraveSoftware/Brave-Browser/Application/brave.exe"
        brave.exe
        "$pf/Google/Chrome/Application/chrome.exe"
        "$pf86/Google/Chrome/Application/chrome.exe"
        "$lad/Google/Chrome/Application/chrome.exe"
        chrome.exe
      )
      ;;
    *)
      echo "browser: unsupported operating system: $os" >&2
      return 1
      ;;
  esac

  for candidate in "${candidates[@]}"; do
    if [[ "$candidate" == */* ]]; then
      [[ -x "$candidate" ]] && browser="$candidate" && break
    elif command -v "$candidate" > /dev/null 2>&1; then
      browser="$(command -v "$candidate")" && break
    fi
  done

  if [[ -z "$browser" ]]; then
    echo "browser: no Brave Origin, Brave or Google Chrome installation found." >&2
    return 1
  fi

  print -r -- "$browser"
}

_browser_launch() {
  local mode="$1" os executable profile_dir
  local -a args
  shift

  os="$(uname -s)" || return 1
  executable="$(_browser_find "$os")" || return 1

  if [[ "$mode" != "normal" ]]; then
    profile_dir="$(mktemp -d "${TMPDIR:-/tmp}/web-dev.XXXXXXXXXX")" || return 1
    case "$os" in
      MINGW* | MSYS* | CYGWIN*)
        profile_dir="$(cygpath -aw "$profile_dir")" || return 1
        ;;
    esac
    args+=("--user-data-dir=$profile_dir")
  fi

  if [[ "$mode" == "clean-no-security" ]]; then
    args+=(--disable-web-security)
  fi

  echo "browser: launching $executable"
  (
    trap '' HUP
    exec "$executable" "${args[@]}" "$@"
  ) < /dev/null > /dev/null 2>&1 &
}

# Use the existing browser profile and forward all arguments.
browser() {
  _browser_launch normal "$@"
}

# Use a fresh browser profile with normal web security.
browser-clean() {
  _browser_launch clean "$@"
}

# Use only for local development: fresh profile with web security disabled.
browser-clean-no-security() {
  _browser_launch clean-no-security "$@"
}
