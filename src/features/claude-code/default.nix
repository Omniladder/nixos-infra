# claude-code feature: Claude Code, Anthropic's command-line coding agent.
# Turns on when "claude-code" is in my.features.
#
# The package is unfree, so allowUnfree is set here (same as omniladder-vscode).
# Sign-in is done per user with `claude` on first run; credentials stay in ~/.claude
# and are not part of this config.
{ config, lib, pkgs, ... }:
let enabled = lib.elem "claude-code" config.my.features;
in {
  config = lib.mkIf enabled {
    nixpkgs.config.allowUnfree = true;
    environment.systemPackages = [ pkgs.claude-code ];
  };
}
