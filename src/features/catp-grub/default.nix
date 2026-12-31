# catp-grub: GRUB as the boot loader (UEFI, ESP at /boot) with the catp theme.
# Turns on when "catp-grub" is in my.features.
#
# The theme directory (theme/: theme.txt, fonts, images, icons) is built from this folder, plus
# JetBrains Mono converted to GRUB's font format at the sizes and weights theme.txt uses.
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
    mkfont() {
      ${pkgs.grub2_efi}/bin/grub-mkfont --size "$2" --name "JetBrains Mono" \
        --output "$out/jetbrains-mono-$2.pf2" \
        "${pkgs.jetbrains-mono}/share/fonts/truetype/JetBrainsMono-$1.ttf"
    }
    mkfont Regular 18
    # GRUB fonts have no anti-aliasing, so the menu uses a larger, heavier cut to look smoother.
    mkfont Medium 24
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
      # Ask for the panel's native mode first, so the firmware does not scale the menu.
      gfxmodeEfi = "1920x1080,auto";
      inherit theme;
      extraEntries = ''
        menuentry "UEFI Firmware Settings" --class efi {
          fwsetup
        }
      '';
    };
  };
}
