# nix packaging: tools for writing, building and comparing Nix packages and systems.
#
# Roles turn it on with my.packaging.nix.enable = true.
#
# Nix itself is not here: it comes from the machine, and a second version would shadow it.
#
# No linters, formatters or language servers here, on purpose.
{
  config,
  lib,
  pkgs,
  ...
}:
let
  cfg = config.my.packaging.nix;
in
{
  imports = [ ../fullstack ];

  options.my.packaging.nix.enable = lib.mkEnableOption "Nix packaging tools";

  config = lib.mkIf cfg.enable {
    my.packaging.fullstack.enable = true; # databases, frontend

    environment.systemPackages = [
      pkgs.nix-init # writes a first package from a source URL
      pkgs.nurl # prints the fetcher call and hash for a repo URL
      pkgs.nix-update # bumps a package's version and hashes
      pkgs.nix-output-monitor # nom: readable build progress
      pkgs.nix-tree # browse what a build depends on
      pkgs.nix-diff # why two derivations differ
      pkgs.nvd # package changes between two system builds
    ];
  };
}
