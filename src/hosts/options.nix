# Schema for hardware facts that shared modules read. Sets no values:
# each host sets its own in hosts/<machine>/hardware.nix.
#
# Only facts that a shared module consumes belong here. Drivers, firmware and
# microcode live in the host's facter.json and never pass through my.hardware.
{ lib, ... }: {
  options.my.hardware.disk = lib.mkOption {
    type = lib.types.str;
    description = "Whole-disk /dev/disk/by-id path to install onto. Disko WIPES this disk on install.";
  };
}
