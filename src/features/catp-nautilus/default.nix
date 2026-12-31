# catp-nautilus feature: Nautilus (GNOME Files), the graphical file manager, as the backup to yazi
# (features/catp-yazi). Handy for dragging files into other apps, thumbnails and USB drives.
#
# The catp colors and folder icons come from features/catp-gtk, which themes every GTK app;
# without that feature Nautilus still works but looks like stock GNOME.
#
# The role decides which key opens it (roles/laptop-station/set-default-apps.nix).
#
# Turns on when "catp-nautilus" is in my.features.
{
  config,
  lib,
  pkgs,
  ...
}:
let
  enabled = lib.elem "catp-nautilus" config.my.features;
in
{
  config = lib.mkIf enabled {
    environment.systemPackages = [ pkgs.nautilus ];

    # Trash, USB drives, phones and network folders. Nautilus shows none of them without it.
    services.gvfs.enable = true;
    # Quick preview: press Space on a file.
    services.gnome.sushi.enable = true;
  };
}
