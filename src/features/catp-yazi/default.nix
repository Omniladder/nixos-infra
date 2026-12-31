# catp-yazi feature: yazi, the terminal file explorer from my.default-apps, in the catp
# (Catppuccin Mocha, mauve accent) palette. The colors are in ./theme.toml.
#
# yazi draws icons with a Nerd Font, so that is installed here. The nixpkgs package brings its own
# preview tools (images, video, PDF, archives).
#
# In a shell, "y" opens yazi and leaves you in the folder you were in when you quit it (q; use Q
# to stay where you started).
#
# Nothing here depends on another feature. The role decides whether yazi is the default file
# explorer (roles/laptop-station/set-default-apps.nix).
#
# Turns on when "catp-yazi" is in my.features.
{
  config,
  lib,
  pkgs,
  ...
}:
let
  enabled = lib.elem "catp-yazi" config.my.features;

  # Syntax colors for the text and code preview (the same theme file bat uses).
  previewTheme = pkgs.catppuccin.override {
    variant = "mocha";
    themeList = [ "bat" ];
  };
in
{
  config = lib.mkIf enabled {
    fonts.packages = [ pkgs.nerd-fonts.jetbrains-mono ];

    home-manager.sharedModules = [
      {
        programs.yazi = {
          enable = true;
          shellWrapperName = "y";
          theme = lib.recursiveUpdate (lib.importTOML ./theme.toml) {
            mgr.syntect_theme = "${previewTheme}/bat/Catppuccin Mocha.tmTheme";
          };
        };
      }
    ];
  };
}
