# git-omniladder feature: git version control system
# Turns on when "git-omniladder" is in my.features.
{ config, lib, pkgs, ... }:
let enabled = lib.elem "git-omniladder" config.my.features;
in {
  config = lib.mkIf enabled {
    environment.systemPackages = [ pkgs.git ];
  };
}
