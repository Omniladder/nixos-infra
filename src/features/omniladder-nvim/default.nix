# omniladder-nvim feature: neovim, the editor (secondary) from my.default-apps.
# Turns on when "omniladder-nvim" is in my.features.
#
# ~/.config/nvim is a home-manager-managed symlink into the Nix store, pointing at
# the nvim-config flake input (github:Omniladder/nvim-config, pinned in flake.lock
# like every other input). ./switch.sh re-pins this one input to master's current
# tip before every switch, so it's always up to date without making evaluation
# impure — plain `nix build` / `nix flake check` work normally.
{ config, lib, pkgs, inputs, ... }:
let enabled = lib.elem "omniladder-nvim" config.my.features;
in {
  config = lib.mkIf enabled {
    environment.systemPackages = [ pkgs.neovim pkgs.ripgrep ];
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

    home-manager.sharedModules = [{
      home.file.".config/nvim".source = inputs.nvim-config;
    }];
  };
}
