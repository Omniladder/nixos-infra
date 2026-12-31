# catp-qt feature: Qt apps in the catp (Catppuccin Mocha, mauve accent) palette, to match
# features/catp-gtk.
#
# Outside KDE, qt5ct and qt6ct are what let Qt apps take a color scheme. They load ./colors.conf
# into Fusion, the style built into Qt. (The Adwaita style for Qt has its greys built in, so it
# would not show these colors.) File dialogs go through the desktop portal, so they are the same
# ones GTK apps show.
#
# Apps read this through QT_QPA_PLATFORMTHEME, which is set at login. The login screen has its own
# theme (features/catp-sddm).
#
# Nothing here depends on another feature.
#
# Turns on when "catp-qt" is in my.features.
{ config, lib, ... }:
let
  enabled = lib.elem "catp-qt" config.my.features;

  # qt5ct (Qt 5) and qt6ct (Qt 6) take the same settings.
  settings = {
    Appearance = {
      style = "Fusion";
      custom_palette = true;
      color_scheme_path = "${./colors.conf}";
      standard_dialogs = "xdgdesktopportal";
    };
  };
in
{
  config = lib.mkIf enabled {
    home-manager.sharedModules = [
      {
        qt = {
          enable = true;
          platformTheme.name = "qtct";
          qt5ctSettings = settings;
          qt6ctSettings = settings;
        };
      }
    ];
  };
}
