# catp-swaync: the notification daemon and notification center (SwayNotificationCenter) in the
# catp (Catppuccin Mocha) palette (see style.css). Opened with leader+N (my.default-apps.notificationCenter).
#
# Notifications pop up in the top right and go away after a few seconds. They are kept in the
# notification center (the history panel), which opens and closes with the command in
# my.default-apps.notificationCenter. The waybar bell (catp-waybar) reads
# my.default-apps.notificationStatus. The role (roles/laptop-station) sets both commands.
#
# The daemon runs as a systemd user service that starts with the graphical session (the same way
# the waybar service does), so niri does not need a spawn line.
#
# Nothing here depends on another feature: it installs its own package, config and style.
#
# Turns on when "catp-swaync" is in my.features.
{
  config,
  lib,
  pkgs,
  ...
}:
let
  enabled = lib.elem "catp-swaync" config.my.features;
in
{
  config = lib.mkIf enabled {
    fonts.packages = [ pkgs.nerd-fonts.jetbrains-mono ];

    home-manager.sharedModules = [
      {
        # libnotify gives the notify-send command for testing; apps do not need it, they talk to
        # swaync over D-Bus.
        home.packages = [ pkgs.libnotify ];

        services.swaync = {
          enable = true;
          style = ./style.css;
          settings = {
            positionX = "right";
            positionY = "top";
            layer = "overlay";
            control-center-layer = "top";
            layer-shell = true;
            cssPriority = "application";

            # Popups sit under the bar, on the same 16px niri gap as the waybar pills.
            control-center-margin-top = 10;
            control-center-margin-bottom = 10;
            control-center-margin-right = 10;
            control-center-margin-left = 0;

            notification-window-width = 380;
            control-center-width = 380;
            control-center-height = 600;
            fit-to-screen = true;
            notification-icon-size = 48;

            # Animation length in milliseconds for popups appearing and going away.
            transition-time = 300;
            notification-body-image-height = 100;
            notification-body-image-width = 200;
            image-visibility = "when-available";

            # Seconds. Low-urgency popups go sooner, critical ones stay until dismissed.
            timeout = 5;
            timeout-low = 3;
            timeout-critical = 0;

            hide-on-action = true;
            keyboard-shortcuts = true;
            script-fail-notify = true;

            widgets = [
              "title"
              "dnd"
              "notifications"
            ];
            widget-config = {
              title = {
                text = "Notifications";
                clear-all-button = true;
                button-text = "Clear";
              };
              dnd = {
                text = "Do not disturb";
              };
            };
          };
        };
      }
    ];
  };
}
