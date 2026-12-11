#!/usr/bin/env zsh

# nvm-windows is a native Windows program that puts node on the Windows PATH,
# so there is nothing to source.
case "$(uname -s)" in
  MINGW* | MSYS* | CYGWIN*)
    return 0
    ;;
esac

local NVM_DIR="$HOME/.nvm"
if [[ -s "$NVM_DIR/nvm.sh" ]]; then
  export NVM_DIR
  source "$NVM_DIR/nvm.sh"
fi
