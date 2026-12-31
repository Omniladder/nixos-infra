# catp-waybar: the Waybar top bar in the catp (Catppuccin Mocha) palette, fully opaque.
#
# Layout:
#   left    app launcher (my.default-apps.appLauncher), current output, workspaces (niri)
#   center  clock
#   right   brightness bar, volume bar, battery, power button
#
# Volume and brightness show a level bar and change by scrolling over them (scroll up = louder or
# brighter, scroll down = quieter or dimmer); clicking the volume module toggles mute. The helper
# is ./catp-waybar.sh, built with its own tools.
#
# The power button always shows. It runs my.catp-waybar.powerCommand, which is null for now, so
# clicking it does nothing until a power menu is passed in (the same way as the lock screen).
#
# Waybar is the bar only. Nothing here starts niri or wofi; the output and workspace modules need a
# niri session. home-manager's waybar service starts the bar with graphical-session.target.
#
# Nothing here depends on another feature: it installs its own font and its own brightnessctl
# udev rule (catp-eww has its own copy too; each feature declares what it needs).
#
# Turns on when "catp-waybar" is in my.features.
{ config, lib, pkgs, ... }:
let
  enabled = lib.elem "catp-waybar" config.my.features;
  cfg = config.my.catp-waybar;
  d = config.my.default-apps;

  status = pkgs.writeShellApplication {
    name = "catp-waybar";
    # niri is not bundled: the output module calls "niri" from PATH (the niri session provides it).
    runtimeInputs = with pkgs; [
      coreutils
      gawk
      jq
      wireplumber # wpctl
      brightnessctl
    ];
    text = builtins.readFile ./catp-waybar.sh;
  };
  exe = lib.getExe status;

  # A Nerd Font glyph from its codepoint (BMP only), e.g. glyph "F313". Nix has no \u escape,
  # so the JSON parser does the decoding.
  glyph = hex: builtins.fromJSON ''"\u${hex}"'';

  hasLauncher = d.appLauncher != null;


  modules = {
    "custom/launcher" = {
      format = glyph "F313"; # nf-linux-nixos
      tooltip = false;
      # The default launcher already toggles (see roles/laptop-station/set-default-apps.nix).
      on-click = lib.mkIf hasLauncher d.appLauncher;
    };

    "custom/output" = {
      exec = "${exe} output";
      return-type = "json";
      interval = 1;
      tooltip = false;
    };

    "niri/workspaces" = {
      format = "{index}";
    };

    "clock" = {
      format = "{:%-I:%M %p}";
      tooltip-format = "{:%A, %d %B %Y}";
    };

    "custom/volume" = {
      exec = "${exe} volume";
      return-type = "json";
      interval = 2;
      on-click = "${exe} volume mute";
      on-scroll-up = "${exe} volume down";
      on-scroll-down = "${exe} volume up";
      tooltip = false;
    };

    "custom/brightness" = {
      exec = "${exe} brightness";
      return-type = "json";
      interval = 5;
      on-scroll-up = "${exe} brightness down";
      on-scroll-down = "${exe} brightness up";
      tooltip = false;
    };

    "battery" = {
      interval = 30;
      states = {
        warning = 30;
        critical = 15;
      };
      format = "{icon} {capacity}%";
      format-charging = "󰂄 {capacity}%";
      format-plugged = "󰚥 {capacity}%";
      format-icons = [ "󰁺" "󰁻" "󰁼" "󰁽" "󰁾" "󰁿" "󰂀" "󰂁" "󰂂" "󰁹" ];
      tooltip-format = "{timeTo} · {capacity}%";
    };

    "custom/power" = {
      format = glyph "F011"; # nf-fa-power_off
      tooltip = false;
      on-click = lib.mkIf (cfg.powerCommand != null) cfg.powerCommand;
    };
  };

  leftModules = lib.optional hasLauncher "custom/launcher" ++ [ "custom/output" "niri/workspaces" ];
  rightModules = [
    "custom/brightness"
    "custom/volume"
    "battery"
    "custom/power"
  ];
in {
  options.my.catp-waybar.powerCommand = lib.mkOption {
    type = lib.types.nullOr lib.types.str;
    default = null;
    description = "Command the power button runs (power menu, logout, suspend). The button does nothing while this is null.";
  };

  config = lib.mkIf enabled {
    # Icons are Nerd Font glyphs; the bar uses "JetBrainsMono Nerd Font".
    fonts.packages = [ pkgs.nerd-fonts.jetbrains-mono ];

    # brightnessctl's udev rule hands the backlight to the "video" group, so the bar can
    # change brightness without root. The user must be in that group (see laptop-station).
    services.udev.packages = [ pkgs.brightnessctl ];

    home-manager.sharedModules = [ {
      programs.waybar = {
        enable = true;
        systemd.enable = true;
        style = ./style.css;
        settings.mainBar = {
          layer = "top";
          position = "top";
          height = 40;
          spacing = 0;
          exclusive = true;
          "modules-left" = leftModules;
          "modules-center" = [ "clock" ];
          "modules-right" = rightModules;
        } // modules;
      };
    } ];
  };
}
