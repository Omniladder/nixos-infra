#!/usr/bin/env bash
# Rebuilds and switches a host, first re-pinning nvim-config to master's current
# tip so the editor config is always fresh (see src/features/omniladder-nvim).
# Run from anywhere; location is resolved from the script's own path, not $PWD.
set -euo pipefail

host="${1:?usage: ./switch.sh <host> [extra nixos-rebuild args]}"
shift

script_dir="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
src="$script_dir/src"

nix flake update nvim-config --flake "$src" \
  || echo "warning: couldn't update nvim-config, using the locked version" >&2

nixos-rebuild switch --sudo --flake "$src#$host" "$@"

