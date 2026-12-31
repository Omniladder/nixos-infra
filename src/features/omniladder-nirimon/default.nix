# omniladder-nirimon feature: nirimon, a TUI monitor configuration tool for niri
# (visual layout, drag-and-drop, profiles). Turns on when "omniladder-nirimon" is
# in my.features.
#
# Personal, for the omniladder user's own use only. It is installed in that user's
# home-manager profile (home.packages), not system-wide, so it is not part of the
# shared system environment. Nothing here is meant for other users or hosts.
#
# The profile is a symlink into this repo (not a copy in the Nix store), so edits
# made in nirimon save straight into default.json here. The path is the laptop's
# checkout; the file must be committed for the repo to rebuild elsewhere.
#
# A user service applies the "default" profile at login. nirimon only applies a
# profile when asked (it does not do it on its own, and changes made live are lost on
# a niri reload), so this service runs `nirimon -profile default` once niri is up and
# every monitor named in the profile is connected. It waits up to 60 seconds for that,
# then applies the profile anyway so a missing monitor still gets the rest of the layout.
{
  config,
  lib,
  pkgs,
  ...
}:
let
  enabled = lib.elem "omniladder-nirimon" config.my.features;
  profileName = "default";
  profilePath = "/home/omniladder/nixos-infra/src/features/omniladder-nirimon/default.json";

  applyProfile = pkgs.writeShellApplication {
    name = "nirimon-apply-profile";
    runtimeInputs = [
      pkgs.jq
      pkgs.niri
    ];
    text = ''
      profile="''${XDG_CONFIG_HOME:-$HOME/.config}/nirimon/profiles/${profileName}.json"
      wanted=$(jq -r '.monitors[].name' "$profile")

      # niri msg --json outputs is an object keyed by output name.
      for _ in $(seq 60); do
        if outputs=$(niri msg --json outputs 2>/dev/null); then
          ready=1
          for m in $wanted; do
            jq -e --arg m "$m" 'has($m)' <<<"$outputs" >/dev/null || ready=0
          done
          [ "$ready" = 1 ] && break
        fi
        sleep 1
      done

      exec ${pkgs.nirimon}/bin/nirimon -profile ${profileName}
    '';
  };
in
{
  config = lib.mkIf enabled {
    home-manager.sharedModules = [
      ({ config, ... }: {
        home.packages = [ pkgs.nirimon ];

        home.file.".config/nirimon/profiles/${profileName}.json".source =
          config.lib.file.mkOutOfStoreSymlink profilePath;

        systemd.user.services.nirimon-profile = {
          Unit = {
            Description = "Apply the nirimon ${profileName} monitor profile after niri starts";
            After = [ "niri.service" ];
            BindsTo = [ "niri.service" ];
            PartOf = [ "graphical-session.target" ];
          };
          Service = {
            Type = "oneshot";
            RemainAfterExit = true;
            ExecStart = "${applyProfile}/bin/nirimon-apply-profile";
          };
          Install.WantedBy = [ "niri.service" ];
        };
      })
    ];
  };
}
