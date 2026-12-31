# omniladder-nvim feature: neovim, the editor (secondary) from my.default-apps.
# Turns on when "omniladder-nvim" is in my.features.
#
# ~/.config/nvim is a symlink to a local git checkout, ~/configs/nvim-config (not a copy
# in the Nix store), so edits apply the next time nvim starts, with no commit or switch.
# The config is therefore not pinned here: a rollback of the system does not roll it back
# (use git in the checkout), and other machines only see changes that were pushed.
#
# If the checkout is missing (a new machine), activation clones it. An existing checkout is
# never touched, so pull it by hand. The clone uses https, which needs no key; pushes use ssh.
{
  config,
  lib,
  pkgs,
  ...
}:
let
  enabled = lib.elem "omniladder-nvim" config.my.features;
  repo = "Omniladder/nvim-config";
in
{
  config = lib.mkIf enabled {
    environment.systemPackages = [
      pkgs.neovim
      pkgs.ripgrep
      # nvim-treesitter downloads and compiles a parser per language, with these two.
      pkgs.tree-sitter
      pkgs.gcc
    ];
    # Shorthand: "v" opens neovim.
    environment.shellAliases.v = "nvim";

    # Default editor and man pager, system-wide (keeps the zsh feature
    # editor-agnostic; this is where nvim claims the role instead).
    environment.variables = {
      EDITOR = "nvim";
      VISUAL = "nvim";
      MANPAGER = "nvim +Man!";
    };

    # Icon glyphs (nvim-web-devicons, lualine, etc.) layered on top of whatever
    # font the terminal already uses.
    fonts.packages = [ pkgs.nerd-fonts.symbols-only ];

    home-manager.sharedModules = [
      (
        { config, lib, ... }:
        let
          checkout = "${config.home.homeDirectory}/configs/nvim-config";
        in
        {
          home.file.".config/nvim".source = config.lib.file.mkOutOfStoreSymlink checkout;

          # A failed clone (e.g. no network) only warns; the next switch or boot tries again.
          home.activation.cloneNvimConfig = lib.hm.dag.entryAfter [ "writeBoundary" ] ''
            if [ ! -e ${lib.escapeShellArg checkout} ]; then
              if run env GIT_TERMINAL_PROMPT=0 ${pkgs.coreutils}/bin/timeout 60 \
                ${pkgs.git}/bin/git clone --quiet \
                --config remote.origin.pushurl=git@github.com:${repo}.git \
                https://github.com/${repo}.git ${lib.escapeShellArg checkout}; then
                :
              else
                warnEcho "couldn't clone ${repo}; nvim has no config until it is cloned to ${checkout}"
              fi
            fi
          '';
        }
      )
    ];
  };
}
