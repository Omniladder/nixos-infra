# catp-wlogout feature: wlogout, the logout/power screen, in the catp (Catppuccin Mocha) palette used by
# catp-waybar and catp-eww (crust backdrop, mauve and lavender accents, red for the
# destructive buttons).
#
# wlogout is only the screen. Nothing here opens it: the role points my.default-apps.powerMenu
# at a command that runs it (laptop-station toggles it, and the waybar power button runs it).
# The buttons call commands by name from PATH:
#   lock      my.default-apps.screenLock
#   logout    niri msg action quit (the niri session)
#   suspend, hibernate, shutdown, reboot   systemctl (systemd)
# A missing command just does nothing when its button is pressed.
#
# Nothing here depends on another feature: it installs its own package, layout and style.
#
# Turns on when "catp-wlogout" is in my.features.
{
  config,
  lib,
  pkgs,
  ...
}:
let
  enabled = lib.elem "catp-wlogout" config.my.features;
  d = config.my.default-apps;

  # One block per button, in the order they show. Labels double as the CSS ids below.
  layout = ''
    {
        "label" : "lock",
        "action" : "${d.screenLock}",
        "text" : "Lock",
        "keybind" : "l"
    }
    {
        "label" : "logout",
        "action" : "niri msg action quit --skip-confirmation",
        "text" : "Logout",
        "keybind" : "e"
    }
    {
        "label" : "suspend",
        "action" : "systemctl suspend",
        "text" : "Suspend",
        "keybind" : "s"
    }
    {
        "label" : "hibernate",
        "action" : "systemctl hibernate",
        "text" : "Hibernate",
        "keybind" : "h"
    }
    {
        "label" : "shutdown",
        "action" : "systemctl poweroff",
        "text" : "Shutdown",
        "keybind" : "p"
    }
    {
        "label" : "reboot",
        "action" : "systemctl reboot",
        "text" : "Reboot",
        "keybind" : "r"
    }
  '';

  # Icons come from the wlogout package, so the store path is interpolated here.
  icon = name: ''url("${pkgs.wlogout}/share/wlogout/icons/${name}.png")'';

  style = ''
    * {
        font-family: "JetBrainsMono Nerd Font";
        background-image: none;
        box-shadow: none;
        text-shadow: none;
    }

    window {
        background-color: rgba(17, 17, 27, 0.9);
        color: #cdd6f4;
        font-size: 16px;
    }

    button {
        color: #cdd6f4;
        background-color: rgba(49, 50, 68, 0.5);
        border: 2px solid #313244;
        border-radius: 28px;
        margin: 12px;
        background-repeat: no-repeat;
        background-position: center 35%;
        background-size: 28%;
        transition: background-color 150ms ease, border-color 150ms ease;
    }

    button:focus,
    button:active,
    button:hover {
        background-color: rgba(203, 166, 247, 0.2);
        border-color: #cba6f7;
        outline: none;
    }

    #lock     { background-image: image(${icon "lock"}); }
    #logout   { background-image: image(${icon "logout"}); }
    #suspend  { background-image: image(${icon "suspend"}); }
    #hibernate { background-image: image(${icon "hibernate"}); }
    #shutdown { background-image: image(${icon "shutdown"}); }
    #reboot   { background-image: image(${icon "reboot"}); }

    #shutdown:hover,
    #shutdown:focus,
    #reboot:hover,
    #reboot:focus {
        border-color: #f38ba8;
        background-color: rgba(243, 139, 168, 0.2);
    }

    #logout:hover,
    #logout:focus {
        border-color: #b4befe;
        background-color: rgba(180, 190, 254, 0.2);
    }
  '';
in
{
  config = lib.mkIf enabled {
    fonts.packages = [ pkgs.nerd-fonts.jetbrains-mono ];

    home-manager.sharedModules = [
      {
        # The package is also installed for the user so the power menu toggle finds it on PATH.
        home.packages = [ pkgs.wlogout ];

        xdg.configFile."wlogout/layout".text = layout;
        xdg.configFile."wlogout/style.css".text = style;
      }
    ];
  };
}
