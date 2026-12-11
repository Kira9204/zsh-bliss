#!/usr/bin/env zsh
# Create a new WireGuard client configuration
new-wg-client() {
  wg genkey | tee privatekey | wg pubkey > publickey
}
