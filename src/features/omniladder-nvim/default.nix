# omniladder-nvim feature: neovim, the editor (secondary) from my.default-apps.
# Turns on when "omniladder-nvim" is in my.features.
{ config, lib, pkgs, ... }:
let enabled = lib.elem "omniladder-nvim" config.my.features;
in {
  config = lib.mkIf enabled {
    environment.systemPackages = [ pkgs.neovim pkgs.ripgrep ];
    # Shorthand: "v" opens neovim.
    environment.shellAliases.v = "nvim";
  };
}
