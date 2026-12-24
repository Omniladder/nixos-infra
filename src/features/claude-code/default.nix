# claude-code feature: Claude Code, Anthropic's command-line coding agent.
# Turns on when "claude-code" is in my.features.
#
# The package is unfree, so allowUnfree is set here (same as omniladder-vscode).
# Sign-in is done per user with `claude` on first run; credentials stay in ~/.claude
# and are not part of this config.
#
# Permissions default to "auto" (skip the per-tool prompt) via the managed settings
# file, which Claude Code reads from /etc/claude-code/managed-settings.json on Linux
# and takes precedence over any user or project settings.
{ config, lib, pkgs, ... }:
let enabled = lib.elem "claude-code" config.my.features;
in {
  config = lib.mkIf enabled {
    nixpkgs.config.allowUnfree = true;
    environment.systemPackages = [ pkgs.claude-code ];

    environment.etc."claude-code/managed-settings.json".text = builtins.toJSON {
      permissions = {
        defaultMode = "auto";
      };
    };
  };
}
