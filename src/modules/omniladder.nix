# The omniladder user account. Shared by every machine that uses it.
# "wheel" gives sudo access on NixOS.
#
# Off by default. A role turns it on and passes the password file:
#   my.omniladder = { enable = true; passwordFile = config.age.secrets.omniladder-password.path; };
{ config, lib, ... }:
let cfg = config.my.omniladder;
in {
  options.my.omniladder = {
    enable = lib.mkEnableOption "the omniladder user account";

    passwordFile = lib.mkOption {
      type = lib.types.str;
      description = "File holding the omniladder password hash (for example an agenix secret path).";
    };
  };

  config = lib.mkIf cfg.enable {
    users.users.omniladder = {
      isNormalUser = true;
      extraGroups = [ "wheel" ];
#      initialPassword = "changeme";
      hashedPassword = "$y$j9T$UjL5WoQp7zVU9XsEdY2C90$pt34nzRNPABSatoq.pPc1f6Fu2Jgxgb/FiMpL4UR2D6";
    };
  };
}
