# omniladder-vscode feature: vscode, the secondary editor (VS Code; unfree, so allowUnfree is set here),
# with personal settings and extensions. Turns on when "omniladder-vscode" is in my.features.
#
# The user settings file is a symlink to settings.json here (not a copy in the Nix store), so
# changes made in VS Code save straight into this repo, with no switch. The path is the laptop's
# checkout; the file must be committed for the repo to rebuild elsewhere. Never put secrets in it.
#
# Extensions come from the VS Code marketplace, not nixpkgs. A user service installs whatever
# vscode-extensions.txt lists (publisher.name@version) and is missing, at login and after a switch
# that changes the list. It never removes any. To refresh the list from what is installed:
#   code --list-extensions --show-versions > src/features/omniladder-vscode/vscode-extensions.txt
# Logs: journalctl --user -u vscode-extensions
{
  config,
  lib,
  pkgs,
  ...
}:
let
  enabled = lib.elem "omniladder-vscode" config.my.features;
  settingsPath = "/home/omniladder/nixos-infra/src/features/omniladder-vscode/settings.json";

  installExtensions = pkgs.writeShellApplication {
    name = "vscode-install-extensions";
    runtimeInputs = [
      pkgs.vscode
      pkgs.gnugrep
      pkgs.coreutils
    ];
    text = ''
      installed="$(code --list-extensions --show-versions)"
      failed=0
      while read -r ext; do
        [ -n "$ext" ] || continue
        grep -qixF -- "$ext" <<<"$installed" && continue
        code --install-extension "$ext" --force </dev/null || failed=1
      done < ${./vscode-extensions.txt}
      exit "$failed"
    '';
  };
in
{
  config = lib.mkIf enabled {
    nixpkgs.config.allowUnfree = true;
    environment.systemPackages = [ pkgs.vscode ];

    # Fonts named in settings.json
    fonts.packages = [
      pkgs.monaspace # editor
      pkgs.meslo-lgs-nf # code lens
    ];

    home-manager.sharedModules = [
      ({ config, ... }: {
        xdg.configFile."Code/User/settings.json".source = config.lib.file.mkOutOfStoreSymlink settingsPath;

        systemd.user.services.vscode-extensions = {
          Unit = {
            Description = "Install the VS Code extensions listed in the repo";
            # Retry a few times, e.g. when WiFi is not up yet at login
            StartLimitIntervalSec = 3600;
            StartLimitBurst = 5;
          };
          Service = {
            Type = "oneshot";
            RemainAfterExit = true;
            ExecStart = lib.getExe installExtensions;
            Restart = "on-failure";
            RestartSec = 60;
          };
          Install.WantedBy = [ "default.target" ];
        };
      })
    ];
  };
}
