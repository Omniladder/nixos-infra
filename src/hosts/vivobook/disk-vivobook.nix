# Vivobook disk layout: unencrypted ESP, then one LUKS container holding btrfs
# subvolumes. Disko applies it on install. Other machines get their own file.
{ config, ... }:
let opts = [ "compress=zstd" "noatime" ];
in {
  disko.devices.disk.main = {
    type = "disk";
    device = config.my.hardware.disk;
    content = {
      type = "gpt";
      partitions = {
        ESP = {
          size = "1G";
          type = "EF00";
          content = {
            type = "filesystem";
            format = "vfat";
            mountpoint = "/boot";
            mountOptions = [ "umask=0077" ];
          };
        };
        luks = {
          size = "100%";
          content = {
            type = "luks";
            name = "cryptroot";
            settings.allowDiscards = true;
            content = {
              type = "btrfs";
              extraArgs = [ "-f" ];
              subvolumes = {
                "@root" = { mountpoint = "/";     mountOptions = opts; };
                "@home" = { mountpoint = "/home"; mountOptions = opts; };
                "@nix"  = { mountpoint = "/nix";  mountOptions = opts; };
                # Swapfile size is an open decision (see docs/decisions/hardware-setup.md).
                "@swap" = { mountpoint = "/swap"; swap.swapfile.size = "8G"; };
              };
            };
          };
        };
      };
    };
  };
}
