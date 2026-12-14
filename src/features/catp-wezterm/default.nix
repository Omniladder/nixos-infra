# catp-wezterm feature: wezterm, the terminal (secondary) from my.default-apps.
# Turns on when "catp-wezterm" is in my.features.
{ config, lib, pkgs, ... }:
let enabled = lib.elem "catp-wezterm" config.my.features;
in {
  config = lib.mkIf enabled {
    environment.systemPackages = [ pkgs.wezterm ];
  };
}
