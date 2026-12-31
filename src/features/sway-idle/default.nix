# sway-idle: idle management for any Wayland session. It is not tied to one
# compositor and needs nothing from another feature.
#
# swayidle watches for input and, after each timeout below, runs a command:
#   5 min idle    lock the screen (my.default-apps.screenLock)
#   10 min idle   turn the displays off (my.sway-idle.displayOffCommand, if set)
#   30 min idle   suspend
# It also locks before any suspend (lid close, manual suspend) and when the
# session is locked through logind (loginctl lock-session).
#
# The lock command is my.default-apps.screenLock, so nothing here names a tool.
# The display-off command is an option, set by the role that runs the compositor.
# The swayidle service has only bash on its PATH, so both commands must be full store paths.
#
# Turns on when "sway-idle" is in my.features.
{
  config,
  lib,
  pkgs,
  ...
}:
let
  cfg = config.my.sway-idle;
  d = config.my.default-apps;
  enabled = lib.elem "sway-idle" config.my.features;

in
{
  options.my.sway-idle.displayOffCommand = lib.mkOption {
    type = lib.types.nullOr lib.types.str;
    default = null;
    example = lib.literalExpression ''"''${pkgs.niri}/bin/niri msg action power-off-monitors"'';
    description = "Command that turns the displays off after 10 minutes idle. Null leaves displays on.";
  };

  config = lib.mkIf enabled {
    home-manager.sharedModules = [
      {
        services.swayidle = {
          enable = true;
          # Drops home-manager's default "-w" (wait for each command), so a lock command that runs
          # until unlock can't hold back display-off and suspend.
          extraArgs = [ ];
          timeouts = [
            {
              timeout = 300;
              command = d.screenLock;
            }
          ]
          ++ lib.optional (cfg.displayOffCommand != null) {
            timeout = 600;
            command = cfg.displayOffCommand;
          }
          ++ [
            {
              timeout = 1800;
              command = "${pkgs.systemd}/bin/systemctl suspend";
            }
          ];
          events = {
            before-sleep = d.screenLock;
            lock = d.screenLock;
          };
        };
      }
    ];
  };
}
