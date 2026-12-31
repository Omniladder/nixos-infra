# sunset-hyprlock: the lock screen (hyprlock) in the sunset theme. The palette matches
# sunset-niri and sunset-wofi: backdrop #291F3E, Catppuccin mauve and lavender accents, white text,
# red #E2555B for errors. The background is theme/lock-background.jpg, the
# sunset image darkened and vignetted (made from lock_background.jpg).
#
# hyprlock is only the lock screen. Nothing here starts it: the lock is run by name from
# PATH, e.g. "hyprlock" bound to a key or passed as a lock command. It needs a session that
# supports ext-session-lock (niri does). The PAM service lets it check the login password.
#
# Nothing here depends on another feature: it installs its own font and PAM service.
#
# Turns on when "sunset-hyprlock" is in my.features.
{
  config,
  lib,
  pkgs,
  ...
}:
let
  enabled = lib.elem "sunset-hyprlock" config.my.features;

  # hyprlock's default font is not in nixpkgs' base set, so install the one the rest of the
  # sunset theme uses.
  font = "JetBrainsMono Nerd Font";

  white = "rgb(255, 255, 255)";
  # Muted rose for the placeholder text inside the password box.
  rose = "rgb(143, 103, 108)";
  # Catppuccin Mocha mauve (the catp-sddm accent) and lavender.
  mauve = "rgb(203, 166, 247)";
  lavender = "rgb(180, 190, 254)";
  red = "rgb(226, 85, 91)";
in
{
  config = lib.mkIf enabled {
    security.pam.services.hyprlock = { };
    fonts.packages = [ pkgs.nerd-fonts.jetbrains-mono ];

    home-manager.sharedModules = [
      {
        programs.hyprlock = {
          enable = true;
          settings = {
            general = {
              hide_cursor = true;
              ignore_empty_input = true;
            };

            animations = {
              enabled = true;
              bezier = "easeOutQuint, 0.23, 1, 0.32, 1";
              fade_in = {
                duration = 300;
                bezier = "easeOutQuint";
              };
              fade_out = {
                duration = 300;
                bezier = "easeOutQuint";
              };
            };

            background = [
              {
                monitor = "";
                path = "${./theme/lock-background.jpg}";
                blur_passes = 2;
                blur_size = 6;
                brightness = 0.9;
                vibrancy = 0.15;
                vibrancy_darkness = 0.1;
              }
            ];

            # Clock, date, the user, then the password field, from top to bottom.
            label = [
              {
                monitor = "";
                text = "$TIME";
                color = white;
                font_size = 120;
                font_family = font;
                position = "0, 200";
                halign = "center";
                valign = "center";
              }
              {
                monitor = "";
                text = "cmd[update:60000] date \"+%A, %B %-d\"";
                color = white;
                font_size = 22;
                font_family = font;
                position = "0, 100";
                halign = "center";
                valign = "center";
              }
              {
                monitor = "";
                # Nerd Font padlock glyph (U+F033E) before the user name.
                text = "󰌾  $USER";
                color = rose;
                font_size = 16;
                font_family = font;
                position = "0, -110";
                halign = "center";
                valign = "center";
              }
            ];

            input-field = [
              {
                monitor = "";
                size = "340, 58";
                position = "0, -160";
                halign = "center";
                valign = "center";
                rounding = 29;
                outline_thickness = 2;
                outer_color = mauve;
                inner_color = "rgba(41, 31, 62, 0.85)";
                font_color = white;
                check_color = lavender;
                fail_color = red;
                capslock_color = lavender;
                fail_text = "<i>$FAIL ($ATTEMPTS)</i>";
                fail_transition = 300;
                placeholder_text = "<span foreground=\"##8F676C\"><i>Password</i></span>";
                fade_on_empty = false;
                dots_center = true;
                dots_size = 0.28;
                dots_spacing = 0.35;
                shadow_passes = 1;
              }
            ];
          };
        };
      }
    ];
  };
}
