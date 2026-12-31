# Sets which program fills each default on the laptop. Only the commands are set here.
# The schema for my.default-apps lives in modules/default-apps.nix.
{ pkgs, lib, ... }:
let
  # Toggles the app launcher: a running wofi is closed, otherwise it is opened. The default
  # app launcher is this script, so Super+Space and the waybar launcher button both toggle.
  appLauncherToggle = pkgs.writeShellApplication {
    name = "app-launcher-toggle";
    runtimeInputs = [ pkgs.procps pkgs.wofi ];
    text = ''
      # Match the command line, not the process name: nixpkgs' wofi is a wrapper that runs
      # the real binary as ".wofi-wrapped", so "pkill -x wofi" never matched it.
      pkill -KILL -f '^wofi --show drun$' && exit 0
      exec wofi --show drun
    '';
  };
  # Locks the screen. It starts hyprlock in its own session (setsid -f), so the lock is not a
  # child of the caller. Super+\ and the eww lock button both run this, so they behave the same.
  screenLockCommand = pkgs.writeShellApplication {
    name = "screen-lock";
    runtimeInputs = [ pkgs.util-linux ];
    text = ''
      exec setsid -f hyprlock
    '';
  };
  # Toggles the power menu the same way: a running wlogout is closed, otherwise it is opened.
  # The waybar power button runs this (see roles/laptop-station/default.nix).
  powerMenuToggle = pkgs.writeShellApplication {
    name = "power-menu-toggle";
    runtimeInputs = [ pkgs.procps pkgs.wlogout ];
    text = ''
      pkill -x wlogout && exit 0
      exec wlogout
    '';
  };
in {
  imports = [ ../../modules/default-apps.nix ];

  my.default-apps = {
    browser = "firefox";
    terminal = "wezterm";
    editor = "code";
    appLauncher = lib.getExe appLauncherToggle;
    screenLock = lib.getExe screenLockCommand;
    powerMenu = lib.getExe powerMenuToggle;
    # Notifications (features/catp-swaync): the toggle opens or closes the notification center,
    # and the status command feeds the waybar bell.
    notificationCenter = "swaync-client --toggle-panel --skip-wait";
    notificationStatus = "swaync-client --subscribe-waybar --skip-wait";
  };
}
