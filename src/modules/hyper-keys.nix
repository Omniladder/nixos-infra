# hyper-keys: Caps Lock is the Hyper key on the niri session (xkb "caps:hyper", which
# maps Hyper_L to the Mod3 modifier; see features/sunset-niri). These binds turn the
# Hyper arrow and J/K keys into Page Down / Page Up for the focused app:
#
#   Hyper+J / Hyper+Down  -> Page Down
#   Hyper+K / Hyper+Up    -> Page Up
#
# niri can only run actions, not send keys, so each bind runs wtype, which types the
# key through Wayland's virtual keyboard protocol. Holding a bind repeats it.
#
# Roles turn it on with my.hyperKeys.enable = true. The binds are added to niri through
# my.niri.extraBinds (declared in features/sunset-niri, so that feature must be on too).
{ config, lib, pkgs, ... }:
let
  cfg = config.my.hyperKeys;

  # One bind: Hyper plus the key types the Page key with wtype.
  bind = key: page: "Mod3+${key} repeat=true { spawn \"${pkgs.wtype}/bin/wtype\" \"-k\" \"${page}\"; }";

  binds = lib.concatStringsSep "\n    " [
    (bind "J" "Page_Down")
    (bind "K" "Page_Up")
    (bind "Down" "Page_Down")
    (bind "Up" "Page_Up")
  ];
in {
  options.my.hyperKeys.enable = lib.mkEnableOption "Hyper (Caps Lock) J/K and arrow keys as Page Down / Page Up on niri";

  config = lib.mkIf cfg.enable {
    my.niri.extraBinds = binds;

    environment.systemPackages = [ pkgs.wtype ];
  };
}
