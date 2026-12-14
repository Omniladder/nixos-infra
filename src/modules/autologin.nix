# Autologin: greetd starts a session for one user at boot with no prompt, and
# starts a logout session (by default the same session again) instead of a login
# prompt. Autologin is only safe because the disk is encrypted at rest.
#
# Who logs in and which session starts are set by the role or host, e.g.:
#   my.autologin = { enable = true; user = "omniladder"; session = "niri-session"; };
# The session started after logout is my.autologin.logout (command and user).
{ config, lib, pkgs, ... }:
let cfg = config.my.autologin;
in {
  options.my.autologin = {
    enable = lib.mkEnableOption "greetd autologin";

    user = lib.mkOption {
      type = lib.types.str;
      description = "User logged in automatically at boot.";
    };

    session = lib.mkOption {
      type = lib.types.str;
      description = "Session command started for the user. Must be on the system PATH.";
    };

    # Started by greetd after logout, in place of a login prompt.
    logout = {
      command = lib.mkOption {
        type = lib.types.str;
        default = cfg.session;
        description = "Command started after logout. Defaults to the autologin session.";
      };

      user = lib.mkOption {
        type = lib.types.str;
        default = cfg.user;
        description = "User the logout command runs as. Defaults to the autologin user.";
      };
    };
  };

  config = lib.mkIf cfg.enable {
    services.greetd = {
      enable = true;
      settings = {
        # Runs once at boot: logs straight in, no prompt.
        initial_session = { command = cfg.session; user = cfg.user; };
        # Started after logging out.
        default_session = { command = cfg.logout.command; user = cfg.logout.user; };
      };
    };
  };
}
