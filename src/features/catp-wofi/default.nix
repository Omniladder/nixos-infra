# catp-wofi feature: wofi, the app launcher (my.default-apps.appLauncher).
# Opens the application list with "wofi --show drun".
# Turns on when "catp-wofi" is in my.features.
{ config, lib, pkgs, ... }:
let enabled = lib.elem "catp-wofi" config.my.features;
in {
  config = lib.mkIf enabled {
    environment.systemPackages = [ pkgs.wofi ];
  };
}
