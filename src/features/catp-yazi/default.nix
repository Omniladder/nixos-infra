# catp-yazi feature: yazi, the file explorer (secondary) from my.default-apps.
# Turns on when "catp-yazi" is in my.features.
{ config, lib, pkgs, ... }:
let enabled = lib.elem "catp-yazi" config.my.features;
in {
  config = lib.mkIf enabled {
    environment.systemPackages = [ pkgs.yazi ];
  };
}
