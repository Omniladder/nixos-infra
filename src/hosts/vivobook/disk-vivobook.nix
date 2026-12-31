# Vivobook disk layout: unencrypted ESP, then one LUKS container holding btrfs
# subvolumes. Disko applies it on install. Other machines get their own file.
{ config, lib, ... }:
let
  opts = [
    "compress=zstd"
    "noatime"
  ];
  swapGiB = 20; # a bit more than the 16 GB of RAM
in
{
  # Disko only creates the swapfile on install. Setting the size here too makes NixOS
  # recreate an existing swapfile that has a different size, at the next boot (a swapfile
  # in use can't be replaced). mkForce replaces disko's entry for the same file, which has no size.
  swapDevices = lib.mkForce [
    {
      device = "/swap/swapfile";
      size = swapGiB * 1024; # MiB
    }
  ];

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
                "@root" = {
                  mountpoint = "/";
                  mountOptions = opts;
                };
                "@home" = {
                  mountpoint = "/home";
                  mountOptions = opts;
                };
                "@nix" = {
                  mountpoint = "/nix";
                  mountOptions = opts;
                };
                "@swap" = {
                  mountpoint = "/swap";
                  swap.swapfile.size = "${toString swapGiB}G";
                };
              };
            };
          };
        };
      };
    };
  };
}
