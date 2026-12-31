# omniladder-claude feature: Claude Code, Anthropic's command-line coding agent,
# plus personal TUI/permission preferences. Turns on when "omniladder-claude" is
# in my.features.
#
# Packaged via the claude-code-nix flake input instead of nixpkgs: its own bot
# polls Anthropic's release channel hourly and re-tags within about an hour of a
# new release, well ahead of nixpkgs' update bot. It also wraps the binary with
# DISABLE_AUTOUPDATER=1, so Claude Code's built-in self-updater (which couldn't
# write to the read-only Nix store anyway) never runs — flake.lock is the only
# update path, and `nix flake lock --update-input claude-code` is how to pull a
# newer release in between the repo's regular monthly flake updates.
#
# Sign-in is done per user with `claude` on first run; credentials stay in ~/.claude
# and are not part of this config.
#
# Permissions default to "auto" (skip the per-tool prompt) via the managed settings
# file, which Claude Code reads from /etc/claude-code/managed-settings.json on Linux
# and takes precedence over any user or project settings.
#
# Claude Code's TUI auto-detects between two renderers: "default" (classic,
# inline/scrolling) and "fullscreen" (alternate-screen, flicker-free). This
# pins it to fullscreen via the "tui" key in the user settings file
# (~/.claude/settings.json), instead of leaving it on the auto-detected default.
#
# That user settings file is a symlink to settings.json here (not a copy in the Nix
# store), so changes made in Claude Code (e.g. /config, /model) save straight into this
# repo, with no switch. The path is the laptop's checkout; the file must be committed for
# the repo to rebuild elsewhere. Never put secrets (e.g. API keys under "env") in it.
{
  config,
  lib,
  pkgs,
  inputs,
  ...
}:
let
  enabled = lib.elem "omniladder-claude" config.my.features;
  settingsPath = "/home/omniladder/nixos-infra/src/features/omniladder-claude/settings.json";
in
{
  config = lib.mkIf enabled {
    nixpkgs.overlays = [ inputs.claude-code.overlays.default ];
    environment.systemPackages = [ pkgs.claude-code ];

    environment.etc."claude-code/managed-settings.json".text = builtins.toJSON {
      permissions = {
        defaultMode = "auto";
      };
    };

    home-manager.sharedModules = [
      ({ config, ... }: {
        home.file.".claude/settings.json".source = config.lib.file.mkOutOfStoreSymlink settingsPath;
      })
    ];
  };
}
