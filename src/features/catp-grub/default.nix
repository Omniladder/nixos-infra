# catp-grub: GRUB as the boot loader (UEFI, ESP at /boot) with the catp theme.
# Turns on when "catp-grub" is in my.features.
#
# The theme directory (theme/: theme.txt, fonts, images, icons) is built from this folder.
{
  config,
  lib,
  pkgs,
  ...
}:
let
  enabled = lib.elem "catp-grub" config.my.features;

  theme = pkgs.runCommand "catp-grub" { } ''
    cp -r ${./theme} $out
    chmod -R u+w $out
  '';
in
{
  config = lib.mkIf enabled {
    boot.loader.efi.canTouchEfiVariables = true;
    boot.loader.grub = {
      enable = true;
      efiSupport = true;
      device = "nodev";
      useOSProber = true;
      inherit theme;
      extraEntries = ''
        menuentry "   UEFI Firmware Settings" {
          fwsetup
        }
      '';
    };
  };
}
