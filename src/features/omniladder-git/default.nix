# omniladder-git feature: git version control system
# Turns on when "omniladder-git" is in my.features.
{ config, lib, pkgs, ... }:
let enabled = lib.elem "omniladder-git" config.my.features;
in {
  config = lib.mkIf enabled {
    environment.systemPackages = [ pkgs.git ];

    home-manager.sharedModules = [{
      programs.git = {
        enable = true;

        settings = {
          user.name = "Omniladder";
          user.email = "dustintobrien@gmail.com";
          init.defaultBranch = "main";
          pull.rebase = true;
          push.autoSetupRemote = true;
        };

        ignores = [
          # Nix
          "result"
          "result-*"
          ".direnv"

          # Vim/Neovim
          "*.swp"
          "*.swo"
          "*~"

          # Editors
          ".idea"

          # macOS
          ".DS_Store"

          # Secrets
          ".env"
          ".env.local"
        ];
      };
    }];
  };
}
