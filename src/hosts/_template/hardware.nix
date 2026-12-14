# Copy to hosts/<machine>/hardware.nix and fill in.
{
  # Disk to install onto. List candidates with: ls -l /dev/disk/by-id/
  # Use the whole-disk entry (no -partN suffix). Disko wipes it on install.
  my.hardware.disk = "/dev/disk/by-id/CHANGE-ME";

  # Generate on the machine with: sudo nix run nixpkgs#nixos-facter -- -o facter.json
  facter.reportPath = ./facter.json;
}
