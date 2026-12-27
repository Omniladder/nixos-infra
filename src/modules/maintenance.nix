# Low-maintenance defaults for every workstation: keep the Nix store and boot menu
# from growing without bound, deduplicate store paths weekly, and apply firmware updates.
# Built-in NixOS options only, no new inputs.
{ ... }: {
  # Weekly GC: delete generations older than 30 days. The current and recent
  # generations stay, so rollback from the boot menu still works.
  nix.gc = {
    automatic = true;
    dates = "weekly";
    options = "--delete-older-than 30d";
  };

  # Weekly store optimise: hard-link identical files. Scheduled rather than
  # on every build, so builds stay fast.
  nix.optimise = {
    automatic = true;
    dates = [ "weekly" ];
  };

  # Keep the boot menu short: at most 20 NixOS generations listed.
  # This machine boots with GRUB (catp-grub), so the GRUB option is the one that applies.
  boot.loader.grub.configurationLimit = 20;

  # Firmware updates via LVFS (fwupdmgr). Run `fwupdmgr get-updates` to check.
  services.fwupd.enable = true;
}
