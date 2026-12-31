# omniladder-git feature: git version control system
# Turns on when "omniladder-git" is in my.features.
{
  config,
  lib,
  pkgs,
  ...
}:
let
  enabled = lib.elem "omniladder-git" config.my.features;
in
{
  config = lib.mkIf enabled {
    environment.systemPackages = [ pkgs.git ];

    # Short names for everyday git. Nothing here throws work away; type those commands in full.
    environment.shellAliases = {
      gs = "git status --short --branch";
      gd = "git diff";
      gds = "git diff --staged"; # what the next commit will contain
      ga = "git add";
      gaa = "git add --all";
      gcl = "git clone";
      gcm = "git commit -m";
      gp = "git push";
      gpl = "git pull";
      gsw = "git switch";
      gl = "git log --oneline --graph -20"; # log, not pull as in Oh My Zsh
    };

    home-manager.sharedModules = [
      {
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
            ".envrc" # points at this machine's nixos-infra; commit one with git add -f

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
      }
    ];
  };
}
