#!/usr/bin/env bash
# Rebuilds and switches a host, first re-pinning claude-code to its current upstream tip
# so Claude Code is always fresh (see src/features/omniladder-claude).
# Run from anywhere; location is resolved from the script's own path, not $PWD.
set -euo pipefail

host="${1:?usage: ./switch.sh <host> [extra nixos-rebuild args]}"
shift

script_dir="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
src="$script_dir/src"

nix flake update claude-code --flake "$src" \
  || echo "warning: couldn't update claude-code, using the locked version" >&2

nixos-rebuild switch --sudo --flake "$src#$host" "$@"

