# catp-niri: the niri desktop with the catp config. Only the config is set here; niri itself
# is the stock package. The config goes in /etc/niri/config.kdl, which niri reads when the
# user has no config of their own. Nothing is read from ~/.config.
#
# The programs the config launches (terminal, launcher, lock, etc.) are not included;
# they are installed separately.
#
# Binds for the default apps come from my.default-apps, so changing a default changes its key:
#   leader+Space       app launcher
#   leader+Q           terminal          leader+O     browser
#   leader+E           file explorer     leader+D     editor
#   Alt+Q/O/E/D        secondary terminal/browser/file explorer/editor (Alt is the secondary leader)
#   leader+0..9        default0..default9 (leader+1..9 are no longer workspace binds)
# A default that is null gets no bind.
#
# Turns on when "catp-niri" is in my.features.
{ config, lib, pkgs, ... }:
let
  enabled = lib.elem "catp-niri" config.my.features;
  d = config.my.default-apps;

  # The key every primary bind starts with. Ctrl is the primary leader for now.
  leader = "Ctrl";
  # Secondary apps use their own leader, Alt.
  secondaryLeader = "Alt";

  # One bind: <prefix>+<keys> runs the command. Empty if the command is null.
  bindWith = prefix: keys: command:
    lib.optional (command != null) "${prefix}+${keys} { spawn-sh \"${command}\"; }";
  bind = bindWith leader;
  secondaryBind = bindWith secondaryLeader;

  defaultBinds = lib.concatStringsSep "\n    " (lib.concatLists ([
    (bind "Space" d.appLauncher)
    (bind "Q" d.terminal)
    (bind "O" d.browser)
    (bind "E" d.fileExplorer)
    (bind "D" d.editor)
    (secondaryBind "Q" d.secondary.terminal)
    (secondaryBind "O" d.secondary.browser)
    (secondaryBind "E" d.secondary.fileExplorer)
    (secondaryBind "D" d.secondary.editor)
  ] ++ map (n: bind (toString n) d."default${toString n}") (lib.range 0 9)));

  kdl = pkgs.writeText "catp-niri.kdl"
    (builtins.replaceStrings
      [ "@leader@" "@defaultBinds@" "@wallpaper@" ]
      [ leader defaultBinds "${./theme/wallpaper.png}" ]
      (builtins.readFile ./theme/catp-niri.kdl));
in {
  config = lib.mkIf enabled {
    programs.niri.enable = true;
    environment.etc."niri/config.kdl".source = kdl;
    # niri runs X11 apps through this helper; without it on PATH niri logs
    # "disabling integration" and X11 apps don't work.
    environment.systemPackages = [ pkgs.xwayland-satellite pkgs.awww ];
  };
}
