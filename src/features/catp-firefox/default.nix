# catp-firefox feature: firefox, the web browser from my.default-apps.
# Turns on when "catp-firefox" is in my.features.
{
  config,
  lib,
  pkgs,
  ...
}:
let
  enabled = lib.elem "catp-firefox" config.my.features;
in
{
  config = lib.mkIf enabled {
    environment.systemPackages = [ pkgs.firefox ];
  };
}
