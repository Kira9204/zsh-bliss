#!/usr/bin/env zsh

# Replace ls with lsd if available
if command -v lsd > /dev/null 2>&1; then

  local icons="always"
  # If we are inside an SSH or physical terminal session
  if [[ $(tty) == /dev/tty[1-6] ]]; then
    icons="never"
  fi

  alias ls="lsd --group-dirs=first --color=always --icon $icons"
else
  alias ls="ls --color=auto"
fi

# Replace cat with bat if available
if command -v bat > /dev/null 2>&1; then
  alias cat="bat --paging=never --style=plain"
fi

# Set the default editor to nvim if available
if command -v nvim > /dev/null 2>&1; then
  export EDITOR='nvim'
fi

# Traverse directories
..() { cd ..; }
...() { cd ../..; }
....() { cd ../../..; }

# List with details
alias ll="ls -al"
# List last access time
alias last="ls -lt"
# Synchronize directories with rsync
alias syn="rsync -ah --info=progress2"
alias l="ls"
alias s="ls"
alias ll="ls -l"
alias la="ls -Al"
alias all="ls -Al"
alias sl="ls"
alias cpr="cp -rf"
alias rmr="rm -rf"

# Print the current working directory every time we change it
cd() {
  builtin cd "$@" && ls
}
# Make and change into a directory
mk() {
  mkdir -p "$@" && builtin cd "$@"
}

# Reload the shell configuration
reload() {
  source ~/.zshrc
}

# SSH related aliases
ssh-key-gen() {
  ssh-keygen -t ed25519 -C "$1"
}
ssh-key-copy() {
  ssh-copy-id "$1"
}

# Print details about file permissions
perm() {
  for file in "$@"; do
    if stat --version > /dev/null 2>&1; then
      # GNU stat (Linux)
      perms=$(stat -c "%A" "$file")
      octal=$(stat -c "%a" "$file")
      owner=$(stat -c "%U" "$file")
      group=$(stat -c "%G" "$file")
    else
      # BSD stat (macOS)
      perms=$(stat -f "%Sp" "$file")
      octal=$(stat -f "%Lp" "$file")
      owner=$(stat -f "%Su" "$file")
      group=$(stat -f "%Sg" "$file")
    fi

    # Break it down
    type_char=${perms:0:1}
    u_perms=${perms:1:3}
    g_perms=${perms:4:3}
    o_perms=${perms:7:3}

    case $type_char in
      -) icon="📄" ;; # regular file
      d) icon="📁" ;; # directory
      l) icon="🔗" ;; # symlink
      *) icon="❓" ;;
    esac

    explain() {
      local p=$1
      local out=""
      [[ $p == *r* ]] && out+="read "
      [[ $p == *w* ]] && out+="write "
      [[ $p == *x* ]] && out+="execute"
      print "${out%" "}" # trim trailing space
    }

    print "$icon $file"
    print "   Octal: $octal"
    print "   Owner: $owner ($u_perms - $(explain $u_perms))"
    print "   Group: $group ($g_perms - $(explain $g_perms))"
    print "   Others: $o_perms ($(explain $o_perms))"
    print
  done
}

# Cross platform stat command
st() {
  case "$(uname -s)" in
    Linux)
      stat -c "%A %a %n" "$@"
      ;;
    Darwin | FreeBSD | OpenBSD | NetBSD | DragonFly)
      stat -f "%Sp %Lp %N" "$@"
      ;;
    *)
      print -u2 "st: unsupported operating system"
      return 1
      ;;
  esac
}

# Provide a fallback for the timeout command if it's not available
if ! command -v timeout > /dev/null 2>&1; then
  timeout() {
    sleep "$1"
  }
fi
