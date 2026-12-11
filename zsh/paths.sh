#!/usr/bin/env zsh
case "$(uname -s)" in
  Linux)
    ;;
  Darwin)
    # Postgres CLI utils: brew install libpq
    export PATH="/opt/homebrew/opt/libpq/bin:$PATH"
    # Some docker images does not support the default platform, so we set it explicitly.
    export DOCKER_DEFAULT_PLATFORM="linux/amd64"
    ;;
  MINGW* | MSYS* | CYGWIN*)
    ;;
esac
