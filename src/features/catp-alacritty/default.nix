# catp-alacritty feature: alacritty, the terminal from my.default-apps.
# Turns on when "catp-alacritty" is in my.features.
{
  config,
  lib,
  pkgs,
  ...
}:
let
  enabled = lib.elem "catp-alacritty" config.my.features;
in
{
  config = lib.mkIf enabled {
    fonts.packages = [ pkgs.nerd-fonts.jetbrains-mono ];

    home-manager.sharedModules = [
      {
        programs.alacritty = {
          enable = true;
          settings.font.normal.family = "JetBrainsMono Nerd Font";
          settings.font.size = 14.0;
        };
      }
    ];
  };
}
