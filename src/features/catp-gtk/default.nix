# catp-gtk feature: GTK apps in the catp (Catppuccin Mocha, mauve accent) palette. This covers
# apps without their own colors: file dialogs, the Soteria password window, and any GTK app
# added later. waybar, eww, wofi, wlogout and swaync keep their own style sheets.
#
# The widgets come from adw-gtk3, a theme that gives GTK 3 and plain GTK 4 apps the current GNOME
# look. The colors are in ./colors.css. Newer GNOME (libadwaita) apps ignore the theme but read
# the same color names, so one file covers all three.
#
# Nothing here depends on another feature. For Qt apps see features/catp-qt.
#
# Turns on when "catp-gtk" is in my.features.
{
  config,
  lib,
  pkgs,
  ...
}:
let
  enabled = lib.elem "catp-gtk" config.my.features;
  colors = builtins.readFile ./colors.css;
in
{
  config = lib.mkIf enabled {
    home-manager.sharedModules = [
      {
        gtk = {
          enable = true;
          colorScheme = "dark"; # the palette is dark only
          theme = {
            name = "adw-gtk3-dark";
            package = pkgs.adw-gtk3;
          };
          # Papirus icons with mauve folders.
          iconTheme = {
            name = "Papirus-Dark";
            package = pkgs.catppuccin-papirus-folders.override {
              flavor = "mocha";
              accent = "mauve";
            };
          };
          gtk3.extraCss = colors;

          # Setting the theme here would make home-manager import it into every GTK 4 app, which breaks
          # libadwaita ones. Naming it in settings.ini instead reaches only plain GTK 4 apps.
          gtk4.theme = null;
          gtk4.extraConfig.gtk-theme-name = "adw-gtk3-dark";
          # libadwaita takes its accent from the desktop setting unless it is set here.
          gtk4.extraCss = colors + ''

            :root {
              --accent-bg-color: @accent_bg_color;
              --accent-fg-color: @accent_fg_color;
              --accent-color: @accent_color;
            }
          '';
        };
      }
    ];
  };
}
