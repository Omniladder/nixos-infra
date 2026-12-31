# sunset-wofi feature: wofi, the app launcher (my.default-apps.appLauncher).
# Opens the application list with "wofi --show drun".
# Style (rounded card grid) started from the wofi config at
# https://github.com/apikapikk/Tumbleweed-dotfls/tree/main/wofi, recolored to the
# sunset palette used in sunset-niri.kdl: overview backdrop (#291F3E) as the window
# background, sun-glow orange (#E17845, the niri focus-ring active-color) for the
# selected entry.
# Turns on when "sunset-wofi" is in my.features.
{
  config,
  lib,
  pkgs,
  ...
}:
let
  enabled = lib.elem "sunset-wofi" config.my.features;
in
{
  config = lib.mkIf enabled {
    environment.systemPackages = [ pkgs.wofi ];
    fonts.packages = [ pkgs.nerd-fonts.jetbrains-mono ];

    home-manager.sharedModules = [
      {
        programs.wofi = {
          enable = true;
          settings = {
            width = 900;
            height = 620;
            show = "drun";
            prompt = "Search apps...";
            columns = 6;
            lines = 3;
            allow_images = true;
            image_size = 64;
            hide_scroll = true;
            gtk_dark = true;
            no_actions = true;
            term = config.my.default-apps.terminal;
          };
          style = ''
            * {
                font-family: "JetBrainsMono Nerd Font";
            }

            window {
                margin: 0;
                /* Lighter tint of the #291f3e background, opaque, as an outline. */
                border: 3px solid #4c3d72;
                border-radius: 28px;

                /* Alpha just under 1 works around a wofi bug where a fully
                   opaque background-color isn't clipped to the radius, leaving
                   square corners. */
                background-color: rgba(41, 31, 62, 0.97);
            }

            #outer-box {
                padding: 30px;

                background-color: transparent;
            }

            #input {
                margin-bottom: 24px;

                padding: 14px 18px;

                border: none;
                border-radius: 18px;

                outline: none;

                background-color: #3a2e52;

                color: #f2e9dc;

                font-size: 17px;
                font-weight: 600;
            }

            #scroll {
                margin: 0;
            }

            #inner-box {
                spacing: 16px;
            }

            #entry {
                padding: 14px;

                border: 2px solid transparent;
                border-radius: 20px;

                background-color: transparent;

                transition: all 120ms ease;
            }

            #entry:selected {
                border-color: #4c3d72;
                background-color: #e17845;
            }

            #entry:selected #text {
                color: #291f3e;
            }

            #entry box {
                spacing: 10px;
            }

            #img {
                margin-bottom: 16px;
            }

            #text {
                color: #f2e9dc;

                font-size: 16px;
                font-weight: 600;
            }
          '';
        };
      }
    ];
  };
}
