# podman feature: runs containers, without a daemon and without root.
# Turns on when "podman" is in my.features.
#
# dockerCompat adds a `docker` command that runs podman, so scripts and guides written for
# Docker work. It cannot be on together with virtualisation.docker.
#
# `podman compose` (and so `docker compose`) hands the work to podman-compose.
{
  config,
  lib,
  pkgs,
  ...
}:
let
  enabled = lib.elem "podman" config.my.features;
in
{
  config = lib.mkIf enabled {
    virtualisation.podman = {
      enable = true;
      dockerCompat = true;
    };

    environment.systemPackages = [ pkgs.podman-compose ];
  };
}
