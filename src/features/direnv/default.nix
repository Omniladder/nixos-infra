# direnv feature: enters a project's dev shell on cd into its folder, and leaves it on cd out.
# Turns on when "direnv" is in my.features.
#
# Adds one alias per folder in packaging/: `use-py` writes an .envrc for the py dev shell
# (see flake-parts/language-shells.nix) in the current folder and allows it. A new bundle gets
# its alias without editing this file. fullstack has none: every language bundle includes it.
# An .envrc that is already there is left alone.
#
# The module also turns on nix-direnv, which caches the shell so entering it again is fast.
{ config, lib, ... }:
let
  enabled = lib.elem "direnv" config.my.features;

  bundles = lib.attrNames (
    lib.filterAttrs (name: type: type == "directory" && name != "fullstack") (
      builtins.readDir ../../packaging
    )
  );

  # $HOME is written as is, and direnv fills it in when it loads the file.
  useBundle =
    name:
    ''if [ -e .envrc ]; then echo ".envrc already exists here, not changed"; else echo 'use flake "$HOME/nixos-infra/src#${name}"' > .envrc && direnv allow; fi'';
in
{
  config = lib.mkIf enabled {
    programs.direnv.enable = true;

    environment.shellAliases = lib.listToAttrs (
      map (name: lib.nameValuePair "use-${name}" (useBundle name)) bundles
    );
  };
}
