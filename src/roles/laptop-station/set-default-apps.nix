# Sets which program fills each default on the laptop. Only the commands are set here.
# The schema for my.default-apps lives in modules/default-apps.nix.
{ ... }: {
  imports = [ ../../modules/default-apps.nix ];

  my.default-apps = {
    browser = "firefox";
    terminal = "alacritty";
    editor = "code";
    appLauncher = "wofi --show drun";

    secondary = {
      browser = "chromium";
      terminal = "wezterm";
      fileExplorer = "yazi";
      editor = "nvim";
    };
  };
}
