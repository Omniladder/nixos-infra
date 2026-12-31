# omniladder-vscode feature: vscode, the secondary editor (VS Code; unfree, so allowUnfree is set here).
# Turns on when "omniladder-vscode" is in my.features.
{
  config,
  lib,
  pkgs,
  ...
}:
let
  enabled = lib.elem "omniladder-vscode" config.my.features;
in
{
  config = lib.mkIf enabled {
    nixpkgs.config.allowUnfree = true;
    environment.systemPackages = [ pkgs.vscode ];
  };
}
