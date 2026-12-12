#!/usr/bin/env zsh
local ZSH_DIR="$HOME/.zsh"
# Load dependencies and check for missing ones
# If any dependencies are missing, the script will return early.
source "$ZSH_DIR/deps.sh"

# Shell configuration
source "$ZSH_DIR/paths.sh"
source "$ZSH_DIR/lang.sh"
source "$ZSH_DIR/ls_colors.sh"
source "$ZSH_DIR/deps.sh"
source "$ZSH_DIR/oh-my-zsh/init.sh"
source "$ZSH_DIR/normalize.sh"

local EXPORTS="$ZSH_DIR/exports"
source "$EXPORTS/browser.sh"
source "$EXPORTS/common.sh"
source "$EXPORTS/git.sh"
source "$EXPORTS/java.sh"
source "$EXPORTS/node.sh"
source "$EXPORTS/update.sh"
source "$EXPORTS/vpn.sh"

#source "$ZSH_DIR/export_secrets/secrets.sh"
