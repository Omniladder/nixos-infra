# catp-alacritty feature: alacritty, the terminal from my.default-apps.
# Turns on when "catp-alacritty" is in my.features.
{ config, lib, pkgs, ... }:
let enabled = lib.elem "catp-alacritty" config.my.features;
in {
  config = lib.mkIf enabled {
    environment.systemPackages = [ pkgs.alacritty ];
  };
}
