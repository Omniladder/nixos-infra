# sway-idle: idle management for any Wayland session. It is not tied to one
# compositor and needs nothing from another feature.
#
# swayidle watches for input and, after each timeout below, runs a command:
#   5 min idle    lock the screen ("swaylock -f", found on PATH)
#   10 min idle   turn the displays off (my.sway-idle.displayOffCommand, if set)
#   30 min idle   suspend
# It also locks before any suspend (lid close, manual suspend) and when the
# session is locked through logind (loginctl lock-session).
#
# The lock and display-off commands are options, so nothing here names a tool.
# The default lock is "swaylock -f", found on PATH; if it is not installed, the
# lock does nothing. The role that runs the compositor sets the display-off
# command, e.g. my.sway-idle.displayOffCommand = "niri msg action power-off-monitors";
#
# Turns on when "sway-idle" is in my.features.
{ config, lib, pkgs, ... }:
let
  cfg = config.my.sway-idle;
  enabled = lib.elem "sway-idle" config.my.features;

in {
  options.my.sway-idle.lockCommand = lib.mkOption {
    type = lib.types.str;
    default = "swaylock -f";
    description = "Command that locks the screen. Runs on idle, before suspend, and on loginctl lock-session.";
  };

  options.my.sway-idle.displayOffCommand = lib.mkOption {
    type = lib.types.nullOr lib.types.str;
    default = null;
    example = "niri msg action power-off-monitors";
    description = "Command that turns the displays off after 10 minutes idle. Null leaves displays on.";
  };

  config = lib.mkIf enabled {
    home-manager.sharedModules = [{
      services.swayidle = {
        enable = true;
        timeouts =
          [ { timeout = 300; command = cfg.lockCommand; } ]
          ++ lib.optional (cfg.displayOffCommand != null) {
            timeout = 600;
            command = cfg.displayOffCommand;
          }
          ++ [ { timeout = 1800; command = "${pkgs.systemd}/bin/systemctl suspend"; } ];
        events = {
          before-sleep = cfg.lockCommand;
          lock = cfg.lockCommand;
        };
      };
    }];
  };
}
