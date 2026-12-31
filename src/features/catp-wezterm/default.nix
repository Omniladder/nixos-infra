# catp-wezterm feature: wezterm, the terminal (secondary) from my.default-apps.
# Turns on when "catp-wezterm" is in my.features.
{
  config,
  lib,
  pkgs,
  ...
}:
let
  enabled = lib.elem "catp-wezterm" config.my.features;
in
{
  config = lib.mkIf enabled {
    fonts.packages = [ pkgs.nerd-fonts.jetbrains-mono ];

    home-manager.sharedModules = [
      {
        programs.wezterm = {
          enable = true;
          settings.font = lib.generators.mkLuaInline ''wezterm.font("JetBrainsMono Nerd Font")'';
          settings.font_size = 14.0;
          settings.enable_tab_bar = false;
          settings.color_scheme = "Catppuccin Mocha";
          # Keep the session's SSH_AUTH_SOCK (gcr); wezterm's own per-process socket goes stale in tmux.
          settings.mux_enable_ssh_agent = false;
        };
      }
    ];
  };
}
