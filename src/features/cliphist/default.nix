# cliphist feature: clipboard history for any Wayland session.
#
# Two user services watch the clipboard (text and images) and save each copy to
# ~/.cache/cliphist/db. The newest 500 are kept, and they survive a reboot. Copies that a
# password manager marks as sensitive are not saved; any other copied password is.
#
# This only records. The menu that picks an old copy is my.default-apps.clipboardHistory, set by
# the role. `clipboard-clear` deletes the whole history.
#
# Turns on when "cliphist" is in my.features.
{ config, lib, ... }:
let
  enabled = lib.elem "cliphist" config.my.features;
in
{
  config = lib.mkIf enabled {
    home-manager.sharedModules = [ { services.cliphist.enable = true; } ];

    environment.shellAliases.clipboard-clear = "cliphist wipe";
  };
}
