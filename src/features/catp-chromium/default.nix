# catp-chromium feature: chromium, the web browser (secondary) from my.default-apps.
# Turns on when "catp-chromium" is in my.features.
{
  config,
  lib,
  pkgs,
  ...
}:
let
  enabled = lib.elem "catp-chromium" config.my.features;
in
{
  config = lib.mkIf enabled {
    environment.systemPackages = [ pkgs.chromium ];
  };
}
