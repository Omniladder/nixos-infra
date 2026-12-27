# The omniladder user account. Shared by every machine that uses it.
# "wheel" gives sudo access on NixOS.
#
# Off by default. A role turns it on: my.omniladder.enable = true;
{ config, lib, ... }:
let cfg = config.my.omniladder;
in {
  options.my.omniladder = {
    enable = lib.mkEnableOption "the omniladder user account";
  };

  config = lib.mkIf cfg.enable {
    users.users.omniladder = {
      isNormalUser = true;
      extraGroups = [ "wheel" ];
#      initialPassword = "changeme";
    };

    # home-manager manages this user's home directory whenever the account
    # exists. Requires modules/home-manager.nix to be imported too (it
    # brings in home-manager.nixosModules.home-manager).
    home-manager.users.omniladder = { };
  };
}
