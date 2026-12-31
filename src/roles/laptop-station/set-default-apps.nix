# Sets which program fills each default on the laptop, and the shell aliases that run them.
# The schema for my.default-apps lives in modules/default-apps.nix.
{
  config,
  pkgs,
  lib,
  ...
}:
let
  d = config.my.default-apps;

  # For the aliases: they are typed in a terminal, so a terminal program runs right there instead
  # of in a new window. Leaves other commands, and null, as they are.
  inTerminal =
    command: if command == null then null else lib.removePrefix "${d.terminal} start " command;

  # Toggles the app launcher: a running wofi is closed, otherwise it is opened. The default
  # app launcher is this script, so Super+Space and the waybar launcher button both toggle.
  appLauncherToggle = pkgs.writeShellApplication {
    name = "app-launcher-toggle";
    runtimeInputs = [
      pkgs.procps
      pkgs.wofi
    ];
    text = ''
      # Match the command line, not the process name: nixpkgs' wofi is a wrapper that runs
      # the real binary as ".wofi-wrapped", so "pkill -x wofi" never matched it.
      pkill -KILL -f '^wofi --show drun$' && exit 0
      exec wofi --show drun
    '';
  };
  # Locks the screen. It starts hyprlock in its own session (setsid -f), so the lock is not a
  # child of the caller. Everything that locks runs this. The swayidle service has only bash on
  # PATH, so hyprlock is a store path, and coreutils is added for hyprlock's date label.
  screenLockCommand = pkgs.writeShellApplication {
    name = "screen-lock";
    runtimeInputs = [
      pkgs.coreutils
      pkgs.util-linux
    ];
    text = ''
      exec setsid -f ${lib.getExe pkgs.hyprlock}
    '';
  };
  # Toggles the power menu the same way: a running wlogout is closed, otherwise it is opened.
  # The waybar power button runs this (see roles/laptop-station/default.nix).
  powerMenuToggle = pkgs.writeShellApplication {
    name = "power-menu-toggle";
    runtimeInputs = [
      pkgs.procps
      pkgs.wlogout
    ];
    text = ''
      pkill -x wlogout && exit 0
      exec wlogout
    '';
  };
  # Toggles the clipboard history menu. Picking an entry copies it again, ready to paste.
  # The history itself is recorded by features/cliphist.
  clipboardHistoryToggle = pkgs.writeShellApplication {
    name = "clipboard-history-toggle";
    runtimeInputs = [
      pkgs.cliphist
      pkgs.procps
      pkgs.wl-clipboard
      pkgs.wofi
    ];
    text = ''
      pkill -KILL -f '^[^ ]*wofi --dmenu --prompt Clipboard' && exit 0
      # Closing the menu without a pick makes wofi fail; leave the clipboard alone then.
      # One column, since wofi's own config is a grid for app icons.
      entry=$(cliphist list | wofi --dmenu --prompt Clipboard --columns 1 --lines 12 \
        --insensitive --no-custom-entry --cache-file /dev/null) || exit 0
      [ -n "$entry" ] || exit 0
      cliphist decode <<< "$entry" | wl-copy
    '';
  };
in
{
  imports = [ ../../modules/default-apps.nix ];

  my.default-apps = {
    browser = "firefox";
    terminal = "wezterm";
    # yazi runs in a terminal, so this opens a new wezterm window with it.
    fileExplorer = "wezterm start yazi";
    editor = "wezterm start nvim"; # also a terminal program, so the same as yazi

    # Backups, for when the default above is broken or does not fit.
    browser2 = "chromium";
    terminal2 = "alacritty";
    fileExplorer2 = "nautilus --new-window";
    editor2 = "code";
    default1 = d.fileExplorer2; # Super+1

    appLauncher = lib.getExe appLauncherToggle;
    screenLock = lib.getExe screenLockCommand;
    powerMenu = lib.getExe powerMenuToggle;
    clipboardHistory = lib.getExe clipboardHistoryToggle;
    # Notifications (features/catp-swaync): the toggle opens or closes the notification center,
    # and the status command feeds the waybar bell.
    notificationCenter = "swaync-client --toggle-panel --skip-wait";
    notificationStatus = "swaync-client --subscribe-waybar --skip-wait";
  };

  # Shell aliases for the defaults above, so "lock" in a terminal does what Super+\ does.
  # A default that is not set (null) gets no alias.
  environment.shellAliases = lib.filterAttrs (_: command: command != null) {
    browser = d.browser;
    terminal = d.terminal;
    files = inTerminal d.fileExplorer;
    edit = inTerminal d.editor;
    launcher = d.appLauncher;
    lock = d.screenLock;
    power = d.powerMenu;
    notifications = d.notificationCenter;
    clipboard = d.clipboardHistory;

    # Backups: the same name with a 2.
    browser2 = d.browser2;
    terminal2 = d.terminal2;
    files2 = inTerminal d.fileExplorer2;
    edit2 = inTerminal d.editor2;
  };

  # Makes the file explorer above the one that opens folders for other apps (xdg-open and "open
  # folder" buttons). yazi's own desktop entry does not open a terminal here, so this adds one that
  # does. It is hidden from the app launcher, which already lists yazi.
  environment.systemPackages = [
    (pkgs.makeDesktopItem {
      name = "default-file-explorer";
      desktopName = "File Explorer";
      exec = "${d.fileExplorer} %f";
      mimeTypes = [ "inode/directory" ];
      noDisplay = true;
    })
  ];
  # Nautilus is second, for when the first one is missing.
  xdg.mime.defaultApplications."inode/directory" = [
    "default-file-explorer.desktop"
    "org.gnome.Nautilus.desktop"
  ];
}
