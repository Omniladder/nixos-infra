# hyper-keys: Caps Lock is the Hyper key on the niri session (xkb "caps:hyper", which
# maps Hyper_L to the Mod3 modifier; see features/sunset-niri). These binds turn the
# Hyper arrow and H/J/K/L keys into Home, End, Page Down and Page Up for the focused app:
#
#   Hyper+J / Hyper+Down  -> Page Down
#   Hyper+K / Hyper+Up    -> Page Up
#   Hyper+H / Hyper+Left  -> Home
#   Hyper+L / Hyper+Right -> End
#
# niri can only run actions, not send keys, so each bind runs wtype, which types the
# key through Wayland's virtual keyboard protocol. Holding a bind repeats it.
#
# Roles turn it on with my.hyperKeys.enable = true. The binds are added to niri through
# my.niri.extraBinds (declared in features/sunset-niri, so that feature must be on too).
{
  config,
  lib,
  pkgs,
  ...
}:
let
  cfg = config.my.hyperKeys;

  # One bind: Hyper plus the key types the given key with wtype.
  bind =
    key: target: "Mod3+${key} repeat=true { spawn \"${pkgs.wtype}/bin/wtype\" \"-k\" \"${target}\"; }";

  binds = lib.concatStringsSep "\n    " [
    (bind "J" "Page_Down")
    (bind "K" "Page_Up")
    (bind "Down" "Page_Down")
    (bind "Up" "Page_Up")
    (bind "H" "Home")
    (bind "L" "End")
    (bind "Left" "Home")
    (bind "Right" "End")
  ];
in
{
  options.my.hyperKeys.enable = lib.mkEnableOption "Hyper (Caps Lock) H/J/K/L and arrow keys as Home, End, Page Down and Page Up on niri";

  config = lib.mkIf cfg.enable {
    my.niri.extraBinds = binds;

    environment.systemPackages = [ pkgs.wtype ];
  };
}
