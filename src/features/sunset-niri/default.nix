# sunset-niri: the niri desktop with a sunset-wallpaper theme (colors sampled from the
# wallpaper itself, not Catppuccin). Only the config is set here; niri itself is the stock
# package. The config goes in /etc/niri/config.kdl, which niri reads when the user has no
# config of their own. Nothing is read from ~/.config.
#
# The programs the config launches (terminal, launcher, lock, etc.) are not included;
# they are installed separately.
#
# Binds for the default apps come from my.default-apps, so changing a default changes its key:
#   leader+Space       app launcher
#   leader+Q           terminal          leader+O     browser
#   leader+E           file explorer     leader+D     editor
#   leader+\           lock screen (my.default-apps.screenLock)
#   leader+Ctrl+V      clipboard history (my.default-apps.clipboardHistory)
#   leader+0..9        default0..default9 (leader+1..9 are no longer workspace binds)
# A default that is null gets no bind.
#
# Turns on when "sunset-niri" is in my.features.
{
  config,
  lib,
  pkgs,
  ...
}:
let
  enabled = lib.elem "sunset-niri" config.my.features;
  d = config.my.default-apps;

  # The key every bind starts with.
  leader = "Super";

  # One bind: <prefix>+<keys> runs the command, titled for the show-hotkey-overlay
  # popup. Empty if the command is null.
  bindWith =
    prefix: keys: title: command:
    lib.optional (
      command != null
    ) "${prefix}+${keys} hotkey-overlay-title=\"${title}\" { spawn-sh \"${command}\"; }";
  bind = bindWith leader;

  defaultBinds = lib.concatStringsSep "\n    " (
    lib.concatLists (
      [
        (bind "Space" "App Launcher" d.appLauncher)
        (bind "Q" "Terminal" d.terminal)
        (bind "O" "Browser" d.browser)
        (bind "E" "File Explorer" d.fileExplorer)
        (bind "D" "Editor" d.editor)
        (bind "Backslash" "Lock Screen" d.screenLock)
        (bind "N" "Notifications" d.notificationCenter)
        (bind "Ctrl+V" "Clipboard History" d.clipboardHistory)
      ]
      ++ map (n: bind (toString n) "Default App ${toString n}" d."default${toString n}") (lib.range 0 9)
    )
  );

  kdl = pkgs.writeText "sunset-niri.kdl" (
    builtins.replaceStrings
      [ "@leader@" "@defaultBinds@" "@extraBinds@" "@wallpaper@" "@overviewWallpaper@" ]
      [
        leader
        defaultBinds
        config.my.niri.extraBinds
        "${./theme/sunset.png}"
        "${./theme/sunset-blurred.png}"
      ]
      (builtins.readFile ./theme/sunset-niri.kdl)
  );

  # Cycles the default audio output to the next connected one (leader+Shift+A).
  # See theme/audio-cycle-output.sh for the discovery/switching logic itself.
  # libnotify dropped: notifications are off, so the notify-send call in that
  # script is commented out too.
  audioCycleOutput = pkgs.writeShellApplication {
    name = "audio-cycle-output";
    # pw-dump and wpctl come from the system PipeWire/WirePlumber install; only jq is bundled here.
    runtimeInputs = [ pkgs.jq ];
    text = builtins.readFile ./theme/audio-cycle-output.sh;
  };

  # Matches the cursor { xcursor-theme ... } set in sunset-niri.kdl.
  cursorTheme = pkgs.catppuccin-cursors.mochaDark;
  cursorName = "catppuccin-mocha-dark-cursors";
in
{
  options.my.niri.extraBinds = lib.mkOption {
    type = lib.types.lines;
    default = "";
    description = "Extra niri bind lines, placed in the binds block (modules add their keys here, e.g. modules/fkeys.nix).";
  };

  config = lib.mkIf enabled {
    programs.niri.enable = true;
    environment.etc."niri/config.kdl".source = kdl;
    # niri runs X11 apps through this helper; without it on PATH niri logs
    # "disabling integration" and X11 apps don't work.
    # jq and wl-mirror back the leader+P output-mirroring bind.
    # mako (notification daemon) dropped: notifications are off.
    environment.systemPackages = [
      pkgs.xwayland-satellite
      pkgs.awww
      cursorTheme
      pkgs.jq
      pkgs.wl-mirror
      audioCycleOutput
    ];

    home-manager.sharedModules = [
      {
        home.pointerCursor = {
          enable = true;
          package = cursorTheme;
          name = cursorName;
          size = 24;
          gtk.enable = true;
          x11.enable = true;
        };
      }
    ];
  };
}
