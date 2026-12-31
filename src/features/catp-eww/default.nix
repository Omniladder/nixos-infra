# catp-eww feature: the eww desktop widget (the "CatP" panel): live stats (time,
# weather, battery, CPU/RAM/disk, network, brightness, volume) and power buttons.
# Config lives in ./eww and is linked to ~/.config/eww. Turns on when "catp-eww"
# is in my.features.
#
# Every poll and button calls one helper, catp-eww (./catp-eww.sh). The helper is
# built with its own runtime tools, so nothing depends on what the host happens
# to install. The NixOS-level bits the widget needs (the brightnessctl udev rule,
# the Nerd Font for the icons) are set here too. The lock button runs
# my.default-apps.screenLock, the same command as Super+\ (features/sunset-niri).
{
  config,
  lib,
  pkgs,
  ...
}:
let
  enabled = lib.elem "catp-eww" config.my.features;
  d = config.my.default-apps;

  catp-eww = pkgs.writeShellApplication {
    name = "catp-eww";
    runtimeInputs = with pkgs; [
      coreutils
      gawk
      gnused
      curl
      jq
      systemd # systemctl, loginctl
      brightnessctl
      wireplumber # wpctl
    ];
    # @lockCommand@ is filled in from my.default-apps.screenLock; the lock program is found on PATH.
    text = builtins.replaceStrings [ "@lockCommand@" ] [ d.screenLock ] (
      builtins.readFile ./catp-eww.sh
    );
  };

  eww = "${pkgs.eww}/bin/eww";

  # Runs the daemon in the foreground for systemd to supervise. Opens the window
  # once the daemon answers (it can take a moment after start), then waits on the
  # daemon. Reloads by restarting the unit, which home-manager does when the config changes.
  start = pkgs.writeShellScript "eww-widgets-start" ''
    ${eww} daemon --no-daemonize &
    daemon=$!
    for _ in $(seq 1 50); do
      if ${eww} open windowOne 2>/dev/null; then
        break
      fi
      sleep 0.2
    done
    wait "$daemon"
  '';
in
{
  config = lib.mkIf enabled {
    # Icons are Nerd Font glyphs, and the config uses "JetBrainsMono Nerd Font".
    fonts.packages = [
      pkgs.nerd-fonts.jetbrains-mono
      pkgs.font-awesome
    ];

    # brightnessctl's udev rule hands the backlight to the "video" group, so the
    # widget can change brightness without root. The user must be in that group
    # (see laptop-station).
    services.udev.packages = [ pkgs.brightnessctl ];

    home-manager.sharedModules = [
      ({ config, ... }: {
        home.packages = [
          pkgs.eww
          catp-eww
        ];

        xdg.configFile."eww".source = ./eww;

        systemd.user.services.eww-widgets = {
          Unit = {
            Description = "Eww desktop widgets (catp-eww)";
            After = [ "graphical-session.target" ];
            PartOf = [ "graphical-session.target" ];
            # The unit file doesn't change when the eww config or fonts do, so
            # restart the daemon on those changes; it only reads them at start.
            X-Restart-Triggers = [
              "${./eww}"
              "${pkgs.font-awesome}"
            ];
          };

          Service = {
            # The user's profile (home.packages, where catp-eww lives) and the system
            # profile, in that order.
            Environment = [
              "PATH=/etc/profiles/per-user/${config.home.username}/bin:/run/current-system/sw/bin"
            ];
            ExecStart = "${start}";
            Restart = "on-failure";
            RestartSec = 2;
          };

          Install.WantedBy = [ "graphical-session.target" ];
        };
      })
    ];
  };
}
