#!/usr/bin/env zsh
checkout() {
  git checkout "$@"
}
status() {
  git status
}
add() {
  git add -v "$@"
}
pull() {
  git pull --rebase
}
push() {
  git push
}
pushh() {
  git push -f
}
commit() {
  git commit -m "$1"
}
reset() {
  if [ -z $1 ]; then
    git reset --hard HEAD
  else
    git reset --hard HEAD~$1
  fi
}
rebase() {
  local target="${1:-}"

  if [[ -z "$target" ]]; then
    print -u2 "Usage: rebase <number|commit>"
    return 1
  fi

  if [[ "$target" =~ ^[0-9]+$ ]]; then
    git rebase -i "HEAD~$target"
  else
    git rebase -i "$target"
  fi
}

reset-commit() {
  git commit --amend --reset-author --no-edit
}

log() {
  local command="${1:-}"
  local branch_format
  local -a git_log_args

  case "$command" in
    "")
      git_log_args=(-20)
      branch_format="$(git branch --show-current)"
      ;;
    a | all)
      git_log_args=(-20 --all --source)
      branch_format="%S"
      ;;
    *)
      print "Usage:"
      print "  log       - Displays the latest 20 commits on your current branch"
      print "  log a|all - Displays the latest 20 commits across all refs"
      return 1
      ;;
  esac

  # Build a 256-color ANSI escape sequence for the given foreground/background
  # color numbers (either may be blank to omit that part).
  _ansi_256_color() {
    local fg="$1" bg="$2"
    if [[ -z "$fg" && -z "$bg" ]]; then
      return
    elif [[ -z "$bg" ]]; then
      printf '\033[38;5;%sm' "$fg"
    elif [[ -z "$fg" ]]; then
      printf '\033[48;5;%sm' "$bg"
    else
      printf '\033[38;5;%s;48;5;%sm' "$fg" "$bg"
    fi
  }

  local reset=$'\033[0m'
  local line_number_color="$(_ansi_256_color 6 "")"
  local commit_hash_color="$(_ansi_256_color "" "")"
  local branch_color="$(_ansi_256_color 2 "")"
  local message_color="$(_ansi_256_color 3 "")"

  # awk just wires the pre-built colors around each tab-separated field;
  # all the color-code math happens above, in bash.
  git log "${git_log_args[@]}" --pretty=format:"%h%x09${branch_format}%x09%s" \
    | awk -F '\t' \
      -v reset="$reset" \
      -v line_number_color="$line_number_color" \
      -v commit_hash_color="$commit_hash_color" \
      -v branch_color="$branch_color" \
      -v message_color="$message_color" '
    {
        sub(/^refs\/heads\//, "", $2)
        sub(/^refs\/remotes\//, "", $2)
        printf "%s%2d%s %s%s%s %s%s%s %s%s%s\n",
          line_number_color, NR, reset,
          commit_hash_color, $1, reset,
          branch_color, $2, reset,
          message_color, $3, reset
    }'
}

stash() {
  local command="${1:-}"
  shift
  case "$command" in

    list)
      git stash list
      ;;

    add)
      if [[ $# -eq 0 ]]; then
        print "Usage: stash add \"name\""
        return 1
      fi

      git stash push -m "$*"
      ;;

    pop)
      local target="${1:-0}"
      git stash pop "stash@{$target}"
      ;;

    drop)
      local target="${1:-0}"
      git stash drop "stash@{$target}"
      ;;

    *)
      print "Usage:"
      print "  stash list            - Lists the current stashes"
      print "  stash add \"name\"    - Adds the current stash with a custom name"
      print "  stash pop [<number>]  - Pops the top (0) stash, or the stash number if provided"
      print "  stash drop [<number>] - Drops the top (0) stash, or the stash number if provided"
      return 1
      ;;
  esac
}

grm() {
  if [ -z $1 ]; then
    print -u2 "No argument provided"
    return 1
  fi
  print "Removing $1 from the git cache. Make sure this path is in your .gitignore"
  git rm --cached "$1"
}

# Clean up garbage files
clean() {
  # Remove all .DS_Store files and .idea/.vscode directories recursively
  print "Removing all .DS_Store files and .idea/.vscode directories..."

  # Check if in git repo
  if git rev-parse --git-dir > /dev/null 2>&1; then
    # Remove from git cache first, then delete files
    find . -type f -name "*.DS_Store" -exec git rm --cached {} \; 2> /dev/null
    find . -type d \( -name ".idea" -o -name ".vscode" \) -prune -exec git rm -r --cached --quiet {} \; 2> /dev/null
  fi

  find . -type f -name "*.DS_Store" -ls -delete
  find . -type d \( -name ".idea" -o -name ".vscode" \) -prune -print -exec rm -rf {} +
  print "Done."
}
