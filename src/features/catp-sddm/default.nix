# catp-sddm: SDDM login screen (Wayland) with the Catppuccin Mocha theme, mauve accent.
# Turns on when "catp-sddm" is in my.features.
{ config, lib, pkgs, ... }:
let
  enabled = lib.elem "catp-sddm" config.my.features;

  # Catppuccin SDDM theme, mocha flavour, mauve accent, with the login background image.
  catppuccin-sddm = pkgs.catppuccin-sddm.override {
    flavor = "mocha";
    accent = "mauve";
    loginBackground = true;
  };
in {
  config = lib.mkIf enabled {
    services.displayManager = {
      sddm = {
        enable = true;
        wayland.enable = true;
        # Theme directory name from the catppuccin-sddm package (see its share/sddm/themes).
        theme = "catppuccin-mocha-mauve";
        extraPackages = [ catppuccin-sddm ];
      };
      defaultSession = "niri";
    };
  };
}
